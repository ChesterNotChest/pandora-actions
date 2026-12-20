import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import groovy.json.JsonSlurperClassic
import java.net.HttpURLConnection
import java.net.Proxy
import java.net.SocketTimeoutException
import java.net.URLEncoder
import java.nio.charset.StandardCharsets
import java.time.DayOfWeek
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.OffsetDateTime
import java.time.YearMonth
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters

// 六条业务链的独立 JMeter 回放逻辑。每个线程在窗口开始前建立所需会话（登录不计入
// 业务链计时），随后在 [run_start, run_start+warmup) 与
// [run_start+warmup, run_start+warmup+sample) 两个半开窗口内循环执行。
// 整链与分步骤样本写入 captureDir/samples-<scenario>-<thread>.csv；令牌与口令不落盘。

def scenarios = [
        'task-query', 'task-write', 'task-calendar-browse',
        'journal-write', 'customer-query', 'task-review-and-acceptance'
]
def sampler = ctx.getCurrentSampler()
def mixedMode = (sampler?.getPropertyAsString('perfMode') ?: '').trim() == 'mixed'
def mixedPhase = (sampler?.getPropertyAsString('perfPhase') ?: '').trim()
def mixedTier = (sampler?.getPropertyAsString('perfTier') ?: '').trim()
def mixedThreadsProp = (sampler?.getPropertyAsString('perfThreads') ?: '').trim()
def threadGroupName = ctx.getThreadGroup()?.getName() ?: ''
def label = sampler?.getName() ?: threadGroupName
def scenario = mixedMode ? 'mixed' : (scenarios.contains(threadGroupName) ? threadGroupName : label)
if (!mixedMode && !scenarios.contains(scenario)) {
    throw new AssertionError("unknown-business-scenario: ${scenario}")
}
def activeScenario = scenario
def mixedActive = false
def threadIndex = ctx.getThreadNum()
def baseUrl = props.get('baseUrl', 'http://127.0.0.1:18080').toString().replaceAll('/+$', '')
def captureDir = props.get('captureDir')
def stateDir = props.get('stateDir')
def manifestFileStr = props.get('manifestFile')
def calendarCaptureStr = props.get('calendarCapture') ?:
        'performance/business-flows/calendar-capture.json'
def password = System.getenv('PERF_PASSWORD') ?: props.get('perfPassword')
def warmupSeconds = (props.get('business_warmup_seconds') ?: props.get('warmup_seconds', '60') ?: '60').toString().toInteger()
def sampleSeconds = (props.get('business_sample_seconds') ?: props.get('sample_seconds', '600') ?: '600').toString().toInteger()
if (warmupSeconds < 0 || sampleSeconds <= 0) {
    throw new AssertionError('invalid-window-seconds')
}
if (!password) {
    throw new AssertionError('PERF_PASSWORD missing')
}
if (!manifestFileStr || !new File(manifestFileStr).exists()) {
    throw new AssertionError("manifest missing: ${manifestFileStr}")
}
if (!captureDir) {
    throw new AssertionError('captureDir missing')
}

def require = { ok, message ->
    if (!ok) throw new AssertionError(message)
}
def toInt = { Object value ->
    if (value == null) return 0
    return value instanceof Number ? value.intValue() : value.toString().trim().toInteger()
}
def toLong = { Object value ->
    if (value == null) return 0L
    return value instanceof Number ? value.longValue() : value.toString().trim().toLong()
}
def nowMs = { -> System.currentTimeMillis() }
def isoNow = { -> Instant.now().truncatedTo(ChronoUnit.MILLIS).toString() }
def safeError = { Throwable ex ->
    def text = (ex?.message ?: ex?.getClass()?.simpleName ?: 'error').toString()
    text = text.replaceAll(/[\r\n\t,]+/, ' ').replaceAll(/\s+/, ' ').trim()
    return text.length() > 240 ? text.substring(0, 240) : text
}

def readJsonCached = { String path, String cacheKey ->
    synchronized (props) {
        def cached = props.get(cacheKey)
        if (cached != null) return cached
        def parsed = new JsonSlurperClassic().parse(new File(path))
        props.put(cacheKey, parsed)
        return parsed
    }
}
def manifest = readJsonCached(manifestFileStr, 'businessFlowsManifest:' + manifestFileStr)
def businessDate = (manifest.day ?: '').toString()
require(businessDate, 'manifest day missing')
def chinaOffset = ZoneOffset.ofHours(8)
def chinaToday = { -> LocalDate.now(chinaOffset).toString() }
require(chinaToday() == businessDate,
        "business-date-mismatch: manifest=${businessDate} today=${chinaToday()}")

def encodeParams = { params ->
    if (params == null) return ''
    def pairs = []
    if (params instanceof Map) {
        params.each { k, v ->
            if (v instanceof Collection) v.each { item -> pairs << [k, item] }
            else pairs << [k, v]
        }
    } else {
        params.each { pair -> pairs << [pair[0], pair[1]] }
    }
    pairs.findAll { it[1] != null }.collect { pair ->
        URLEncoder.encode(pair[0].toString(), 'UTF-8') + '=' +
                URLEncoder.encode(pair[1].toString(), 'UTF-8')
    }.join('&')
}

def httpCall = { method, path, params, Map headers, body, token ->
    String url = baseUrl + path
    String qs = encodeParams(params)
    if (qs) url += '?' + qs
    long started = nowMs()
    long t0 = System.nanoTime()
    HttpURLConnection conn = null
    try {
        if (Thread.currentThread().isInterrupted()) {
            return [code: 0, body: '', elapsed_ms: 0L, started_ms: started,
                    ended_ms: started, error: 'stopped']
        }
        conn = (HttpURLConnection) new URL(url).openConnection(Proxy.NO_PROXY)
        conn.setRequestMethod(method)
        conn.setConnectTimeout(10000)
        conn.setReadTimeout(30000)
        conn.setUseCaches(false)
        conn.setInstanceFollowRedirects(false)
        conn.setRequestProperty('Connection', 'close')
        headers.each { k, v -> if (v != null) conn.setRequestProperty(k.toString(), v.toString()) }
        if (token) conn.setRequestProperty('Authorization', 'Bearer ' + token)
        if (body != null) {
            byte[] payload = JsonOutput.toJson(body).getBytes(StandardCharsets.UTF_8)
            conn.setRequestProperty('Content-Type', 'application/json')
            conn.setDoOutput(true)
            conn.setFixedLengthStreamingMode(payload.length)
            try (OutputStream os = conn.getOutputStream()) { os.write(payload) }
        }
        int code = conn.getResponseCode()
        String text = ''
        try {
            InputStream stream = code >= 400 ? conn.getErrorStream() : conn.getInputStream()
            if (stream != null) text = stream.getText('UTF-8')
        } catch (Exception ignoredBody) {
            text = ''
        }
        long ended = nowMs()
        long elapsed = Math.max(0L, Math.round((System.nanoTime() - t0) / 1000000.0d))
        return [code: code, body: text, elapsed_ms: elapsed,
                started_ms: started, ended_ms: ended, error: '']
    } catch (SocketTimeoutException ex) {
        return [code: 0, body: '', elapsed_ms: Math.max(0L, Math.round((System.nanoTime() - t0) / 1000000.0d)),
                started_ms: started, ended_ms: nowMs(), error: 'timeout']
    } catch (Throwable ex) {
        return [code: 0, body: '', elapsed_ms: Math.max(0L, Math.round((System.nanoTime() - t0) / 1000000.0d)),
                started_ms: started, ended_ms: nowMs(), error: 'transport:' + safeError(ex)]
    } finally {
        if (conn != null) {
            try { conn.disconnect() } catch (Exception ignoredDisconnect) {}
        }
    }
}

def parseSuccessData = { Map resp ->
    if (resp.error) throw new AssertionError(resp.error)
    if (resp.code != 200) throw new AssertionError("http-${resp.code}")
    def parsed = null
    try {
        parsed = new JsonSlurper().parseText(resp.body ?: '')
    } catch (Exception ignoredParse) {
        parsed = null
    }
    if (parsed == null) throw new AssertionError('assertion:empty-response')
    if (parsed.success != true) {
        def code = parsed.error?.code ?: 'unknown'
        throw new AssertionError("business-${code}")
    }
    return parsed.data
}

def login = { String username ->
    def resp = httpCall('POST', '/api/auth/login', null, [:],
            [username: username, password: password], null)
    def data = parseSuccessData(resp)
    require(data.token != null && data.token.toString(), 'login-token-missing')
    return data.token.toString()
}

def accounts = manifest.accounts ?: [:]
def businessAccounts = accounts.entrySet().findAll { entry ->
    def uid = 0
    try { uid = entry.key.toString().toInteger() } catch (Exception ignoredUid) { uid = 0 }
    uid >= 1 && uid <= 200 &&
            (entry.value.role == 'head' || entry.value.role == 'employee')
}.collect { entry ->
    [uid: entry.key.toString().toInteger(), acc: entry.value]
}.sort { a, b -> a.uid <=> b.uid }
require(businessAccounts, 'business accounts missing')

def pickBusiness = { int offset ->
    return businessAccounts[Math.floorMod(offset, businessAccounts.size())]
}
def pickEmployee = { int offset ->
    def employees = businessAccounts.findAll { it.acc.role == 'employee' }
    require(employees, 'employee accounts missing')
    return employees[Math.floorMod(offset, employees.size())]
}
def pickCustomerAccount = { int offset ->
    def pool = businessAccounts.findAll { it.uid >= 20 }
    if (!pool) pool = businessAccounts
    return pool[Math.floorMod(offset, pool.size())]
}

// 读取并校验日志线程的键池；预热与采样各自绑定独立账号。
def journalKeys = [warmup: [:], sample: [:]]
if (scenario == 'journal-write' || mixedMode) {
    def pool = manifest.journal_pool
    require(pool != null, 'journal_pool missing in manifest')
    require(pool.business_date == businessDate, 'journal_pool business_date mismatch')
    require(pool.threads != null && toInt(pool.threads) > threadIndex,
            "journal_pool thread ${threadIndex} missing; seeded threads=${pool?.threads}")
    def expectedWarmup = Math.ceil(warmupSeconds / 60.0d) as int
    def expectedSample = Math.ceil(sampleSeconds / 60.0d) as int
    require(toInt(pool.keys_per_thread?.warmup) == expectedWarmup,
            "journal warmup keys per thread mismatch")
    require(toInt(pool.keys_per_thread?.sample) == expectedSample,
            "journal sample keys per thread mismatch")
    ['warmup', 'sample'].each { String win ->
        def entries = (pool.windows?."${win}"?.keys ?: []).findAll { it.thread == threadIndex }
        entries.each { e ->
            require(e.window == win && toInt(e.thread) == threadIndex, 'journal key window/thread mismatch')
            require(e.business_date == businessDate, 'journal key business_date mismatch')
            def iter = toInt(e.iteration)
            require(!journalKeys[win].containsKey(iter), "duplicate journal key iteration ${win}:${iter}")
            journalKeys[win][iter] = [user_id: toInt(e.user_id), username: e.username.toString(),
                                      business_date: e.business_date.toString(),
                                      key: "${win}:${threadIndex}:${iter}".toString()]
        }
        def expectedCount = (win == 'warmup') ? expectedWarmup : expectedSample
        require(journalKeys[win].size() == expectedCount,
                "journal key capacity mismatch ${win}: ${journalKeys[win].size()} != ${expectedCount}")
    }
    def warmUsers = journalKeys.warmup.values().collect { it.user_id } as Set
    def sampleUsers = journalKeys.sample.values().collect { it.user_id } as Set
    require(warmUsers.intersect(sampleUsers).isEmpty(), 'journal warmup/sample key pool overlap')
}

// 会话在预热窗口之前建立，登录耗时不计入业务流程。
def primary = null
def reviewer = null
String primaryUsername
if (scenario == 'journal-write') {
    // 日志链每个键的账号不同，在每轮键开始时单独登录该账号。

} else if (scenario == 'task-query') {
    primary = pickBusiness(threadIndex)
    primaryUsername = "perf${primary.uid}"
} else if (scenario == 'task-write' || scenario == 'task-review-and-acceptance') {
    primary = pickEmployee(threadIndex)
    primaryUsername = "perf${primary.uid}"
    if (scenario == 'task-review-and-acceptance') {
        def head = businessAccounts.find {
            it.acc.role == 'head' && toInt(it.acc.department) == toInt(primary.acc.department)
        }
        require(head != null, "reviewer head missing for department ${primary.acc.department}")
        reviewer = head
        reviewer.username = "perf${head.uid}"
    }
} else if (scenario == 'customer-query') {
    primary = pickCustomerAccount(threadIndex)
    primaryUsername = "perf${primary.uid}"
} else if (scenario == 'task-calendar-browse') {
    primary = pickBusiness(threadIndex)
    primaryUsername = "perf${primary.uid}"
    def captureFile = new File(calendarCaptureStr)
    require(captureFile.exists(), "calendar capture missing: ${calendarCaptureStr}")
    def capture = readJsonCached(calendarCaptureStr, 'businessFlowsCalendarCapture')
    require(capture.status == 'recorded' && capture.recorded == true,
            'calendar-capture-not-recorded: ' + (capture.blocking_reason ?: '需在 Android 模拟器实际录制'))
    require(capture.steps != null && !capture.steps.isEmpty(), 'calendar capture steps missing')
}

// 统一等待所有线程登录后再开始窗口计时；runner 可通过 run_start_ms 固定外部时钟。
def runStartMs
// JMeter properties are shared by all threads in this run.

def waitForAllThreads = {
    int expected = toInt(props.get('expected_threads') ?: '1')
    if (expected <= 1) return
    synchronized (props) {
        int ready = toInt(props.get('businessFlowsReady'))
        props.put('businessFlowsReady', String.valueOf(ready + 1))
    }
    long deadline = nowMs() + 120000L
    while (nowMs() < deadline) {
        synchronized (props) {
            if (toInt(props.get('businessFlowsReady')) >= expected) return
        }
        Thread.sleep(20L)
    }
    throw new AssertionError('session-barrier-timeout')
}

def computeWindowStart = {
    synchronized (props) {
        def configured = props.get('run_start_ms')
        if (configured != null && configured.toString().trim()) {
            return Long.parseLong(configured.toString().trim())
        }
        def existing = props.get('businessFlowsRunStartMs')
        if (existing == null) {
            existing = String.valueOf(nowMs())
            props.put('businessFlowsRunStartMs', existing)
        }
        return Long.parseLong(existing.toString())
    }
}

def captureWriter = null
def captureFileObj = null
def ensureWriter = {
    if (captureWriter != null) return
    captureFileObj = new File(captureDir, "samples-${scenario}-${threadIndex}.csv")
    captureFileObj.parentFile.mkdirs()
    boolean append = mixedMode && captureFileObj.exists() && captureFileObj.length() > 0L
    captureWriter = new PrintWriter(new java.io.FileWriter(captureFileObj, append), true)
    if (!append) {
        captureWriter.println('scenario,window,sample_type,step,thread,iteration,key,business_date,user_id,role,operation,code,success,elapsed_ms,started_ms,ended_ms,error,record_id,content')
    }
}
def csvEsc = { Object v ->
    def text = v == null ? '' : v.toString()
    (text.contains(',') || text.contains('"') || text.contains('\n') || text.contains('\r'))
            ? '"' + text.replace('"', '""').replaceAll(/[\r\n]+/, ' ') + '"' : text
}
def writeRow = { Map row ->
    ensureWriter()
    def values = [
            row.scenario ?: activeScenario, row.window ?: '', row.sample_type ?: 'step', row.step ?: '',
            threadIndex, row.iteration ?: 0, row.key ?: '', row.business_date ?: '',
            row.user_id ?: '', row.role ?: '', row.operation ?: '',
            row.code ?: '', row.success ? 1 : 0, row.elapsed_ms ?: 0,
            row.started_ms ?: '', row.ended_ms ?: '', row.error ?: '',
            row.record_id ?: '', row.content ?: ''
    ]
    captureWriter.println(values.collect { csvEsc(it) }.join(','))
}
def addNativeStepResult = { String stepName, Map resp, boolean success,
                            String errorText, String scenarioName, String roleName ->
    if (!mixedActive) return
    try {
        long s = resp?.started_ms != null ? (resp.started_ms as long) : nowMs()
        long e = resp?.ended_ms != null ? (resp.ended_ms as long) : nowMs()
        if (e < s) e = s
        def sub = org.apache.jmeter.samplers.SampleResult.createTestSample(s, e)
        sub.setSampleLabel("business-step:${scenarioName}:${stepName}")
        sub.setIdleTime(0L)
        sub.setLatency(Math.max(0L, e - s))
        sub.setResponseCode(resp?.code != null ? resp.code.toString() : '0')
        sub.setResponseMessage(success ? 'OK' : (errorText ?: 'failed'))
        sub.setSuccessful(success)
        sub.setDataType(org.apache.jmeter.samplers.SampleResult.TEXT)
        sub.setThreadName(SampleResult.getThreadName())
        SampleResult.addSubResult(sub, false)
    } catch (Throwable ignoredSub) {}
}

def stepSample = { stepName, Map resp, operation, windowName,
                   int iteration, keyText, userId, role,
                   Map extra, Closure verify ->
    long started = resp?.started_ms != null ? (resp.started_ms as long) : nowMs()
    long ended = resp?.ended_ms != null ? (resp.ended_ms as long) : nowMs()
    long elapsed = resp?.elapsed_ms != null ? (resp.elapsed_ms as long) : Math.max(0L, ended - started)
    try {
        def data = parseSuccessData(resp)
        def result = verify(data)
        writeRow([scenario: activeScenario, window: windowName, sample_type: 'step', step: stepName,
                  iteration: iteration, key: keyText, business_date: businessDate, user_id: userId,
                  role: role, operation: operation, code: resp.code, success: true, elapsed_ms: elapsed,
                  started_ms: started, ended_ms: ended, error: '',
                  record_id: (extra?.record_id ?: result?.record_id ?: ''),
                  content: (extra?.content ?: result?.content ?: '')])
        addNativeStepResult(stepName, resp, true, '', activeScenario, role)
        return result ?: data
    } catch (Throwable ex) {
        def errorText = safeError(ex)
        writeRow([scenario: activeScenario, window: windowName, sample_type: 'step', step: stepName,
                  iteration: iteration, key: keyText, business_date: businessDate, user_id: userId,
                  role: role, operation: operation, code: resp?.code ?: 0, success: false,
                  elapsed_ms: elapsed, started_ms: started, ended_ms: ended, error: errorText,
                  record_id: extra?.record_id ?: '', content: extra?.content ?: ''])
        addNativeStepResult(stepName, resp, false, errorText, activeScenario, role)
        throw new AssertionError(errorText)
    }
}

def taskBody = { name, detail, deptId, assignees ->
    String start = isoNow()
    String end = Instant.now().plus(1, ChronoUnit.HOURS).truncatedTo(ChronoUnit.MILLIS).toString()
    return [name: name, detail: detail, startTime: start, endTime: end,
            assigneeUserIds: assignees, departmentId: toInt(deptId), allDay: false]
}
def taskUpdateBody = { String name, String detail ->
    String start = isoNow()
    String end = Instant.now().plus(1, ChronoUnit.HOURS).truncatedTo(ChronoUnit.MILLIS).toString()
    return [name: name, detail: detail, startTime: start, endTime: end, allDay: false]
}
def assertTask = { Map task, long expectedId, Integer expectedCreator, Integer expectedDept,
                   String expectedStatus, String expectedName, Integer expectedResponsible ->
    require(task != null && task.id != null, 'task response missing task/id')
    require(toLong(task.id) == expectedId, "task id mismatch ${task.id} != ${expectedId}")
    if (expectedCreator != null) require(toLong(task.creatorId) == expectedCreator, 'task creator mismatch')
    if (expectedDept != null) require(task.departmentId != null && toInt(task.departmentId) == expectedDept,
            'task department mismatch')
    if (expectedStatus != null) require(task.status?.toString() == expectedStatus,
            "task status mismatch ${task.status} != ${expectedStatus}")
    if (expectedName != null) require(task.name?.toString() == expectedName, 'task name mismatch')
    if (expectedResponsible != null) require(toLong(task.responsibleUserId) == expectedResponsible,
            'task responsible user mismatch')
}

def formatInstant = { Instant value ->
    DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'").withZone(ZoneOffset.UTC).format(value)
}
def calendarRanges = { ->
    LocalDate day = LocalDate.parse(businessDate)
    ZoneOffset offset = ZoneOffset.ofHours(8)
    Instant dayStart = day.atStartOfDay().toInstant(offset)
    Instant dayEnd = day.plusDays(1).atStartOfDay().toInstant(offset).minusMillis(1)
    LocalDate monday = day.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
    Instant weekStart = monday.atStartOfDay().toInstant(offset)
    Instant weekEnd = monday.plusWeeks(1).atStartOfDay().toInstant(offset).minusMillis(1)
    LocalDate monthStart = day.withDayOfMonth(1)
    LocalDate nextMonth = monthStart.plusMonths(1)
    Instant monthStartInstant = monthStart.atStartOfDay().toInstant(offset)
    Instant monthEndInstant = nextMonth.atStartOfDay().toInstant(offset).minusMillis(1)
    def result = [
            month_start: manifest.month_start ?: formatInstant(monthStartInstant),
            month_end: manifest.month_end ?: formatInstant(monthEndInstant),
            week_start: formatInstant(weekStart),
            week_end: formatInstant(weekEnd),
            day_start: formatInstant(dayStart),
            day_end: formatInstant(dayEnd),
            task_id: primary?.acc?.calendar_task_id?.toString() ?: ''
    ]
    // 应用默认月视图会按当前月前后月份预取月网格；用夹具日期动态计算同一组半开区间。
    (-3..2).each { int offsetMonth ->
        YearMonth ym = YearMonth.from(day).plusMonths(offsetMonth)
        LocalDate first = ym.atDay(1)
        LocalDate last = ym.atEndOfMonth()
        LocalDate gridStartDate = first.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
        LocalDate gridEndDate = last.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY))
        String suffix = offsetMonth < 0 ? "m${Math.abs(offsetMonth)}".toString() : "p${offsetMonth}".toString()
        result["month_${suffix}_start".toString()] =
                formatInstant(gridStartDate.atStartOfDay().toInstant(offset))
        result["month_${suffix}_end".toString()] =
                formatInstant(gridEndDate.plusDays(1).atStartOfDay().toInstant(offset).minusMillis(1))
    }
    return result
}
def resolveText = { Object value, Map ranges ->
    if (value == null) return value
    String text = value.toString()
    ranges.each { k, v ->
        text = text.replace('{{' + k + '}}', v.toString())
        text = text.replace('${' + k + '}', v.toString())
    }
    return text
}

def handleTaskQuery = { String windowName, int iteration, int runSeq, String token ->
    def acc = primary.acc
    def listResp = httpCall('GET', '/api/tasks',
            [['keyword', 'PERFMATCH'], ['mineOnly', 'true'], ['page', '0'], ['size', '20']],
            [:], null, token)
    def selected = null
    stepSample('task-list', listResp, 'list', windowName, iteration, '', primary.uid, acc.role, [:]) { data ->
        require(data.total == acc.filter_ids.size(), "task-list total ${data.total} != ${acc.filter_ids.size()}")
        require(data.page == 0 && data.size == 20, 'task-list paging mismatch')
        require(data.items != null && data.items.size() == Math.min(20, acc.filter_ids.size()),
                'task-list item count mismatch')
        def actual = data.items.collect { toLong(it.id) }
        def expected = acc.filter_ids.take(20).collect { toLong(it) }
        require(actual == expected, 'task-list ids/order mismatch')
        selected = data.items[0].id
        return [record_id: selected]
    }
    def detailResp = httpCall('GET', "/api/tasks/${selected}", null, [:], null, token)
    stepSample('task-detail', detailResp, 'detail', windowName, iteration, '', primary.uid, acc.role,
               [record_id: selected]) { data ->
        assertTask(data, toLong(selected), primary.uid, toInt(acc.department), null, null, primary.uid)
        require(data.name?.toString()?.contains('PERFMATCH'), 'task-detail name not PERFMATCH')
    }
}

def handleTaskWrite = { String windowName, int iteration, int runSeq, String token ->
    def acc = primary.acc
    String name1 = "biz-write-${threadIndex}-${runSeq}".toString()
    String detail1 = "detail-create-${threadIndex}-${runSeq}"
    String name2 = "biz-write-updated-${threadIndex}-${runSeq}".toString()
    String detail2 = "detail-updated-${threadIndex}-${runSeq}"
    def createResp = httpCall('POST', '/api/tasks', null, [:],
            taskBody(name1, detail1, acc.department, [primary.uid]), token)
    long taskId = 0L
    stepSample('task-create', createResp, 'create', windowName, iteration, '', primary.uid, acc.role, [:]) { data ->
        def task = data.task
        require(task != null && task.id != null, 'task-create missing task/id')
        taskId = toLong(task.id)
        assertTask(task, taskId, primary.uid, toInt(acc.department), 'PENDING_REVIEW', name1, primary.uid)
        require(task.assigneeIds != null && task.assigneeIds.collect { toLong(it) }.contains(toLong(primary.uid)),
                'task-create assignee mismatch')
        return [record_id: taskId]
    }
    def editResp = httpCall('PUT', "/api/tasks/${taskId}", null, [:],
            taskUpdateBody(name2, detail2), token)
    stepSample('task-update', editResp, 'update', windowName, iteration, '', primary.uid, acc.role,
               [record_id: taskId]) { data ->
        def task = data.task
        assertTask(task, taskId, primary.uid, toInt(acc.department), null, name2, primary.uid)
    }
    def readResp = httpCall('GET', "/api/tasks/${taskId}", null, [:], null, token)
    stepSample('task-readback', readResp, 'readback', windowName, iteration, '', primary.uid, acc.role,
               [record_id: taskId]) { data ->
        assertTask(data, taskId, primary.uid, toInt(acc.department), null, name2, primary.uid)
        require(data.detail == detail2, 'task-readback detail mismatch')
    }
}

def handleTaskCalendar = { String windowName, int iteration, int runSeq, String token ->
    def acc = primary.acc
    def capture = readJsonCached(calendarCaptureStr, 'businessFlowsCalendarCapture')
    def ranges = calendarRanges()
    def steps = capture.steps.findAll { !it.local_only }
    require(!steps.isEmpty(), 'calendar capture has no business requests')
    steps.each { step ->
        def request = step.request
        String method = (request.method ?: 'GET').toString().toUpperCase()
        String path = resolveText(request.path, ranges).toString()
        def params = request.params
        if (params instanceof Map) {
            params = params.collectEntries { k, v ->
                def resolved = (v instanceof Collection) ? v.collect { resolveText(it, ranges) } : resolveText(v, ranges)
                [resolveText(k, ranges), resolved]
            }
        }
        def view = (step.view ?: '').toString()
        String stepName = step.step_name ?: (path.startsWith('/api/tasks/') && path != '/api/tasks'
                ? 'task-detail' : "calendar-${view}".toString())
        boolean expectsFixtureTask = step.containsKey('contains_day')
                ? Boolean.parseBoolean(step.contains_day.toString()) : true
        def resp = httpCall(method, path, params, [:], null, token)
        stepSample(stepName, resp, path.startsWith('/api/tasks/') && path != '/api/tasks' ? 'detail' : 'list',
                   windowName, iteration, '', primary.uid, acc.role,
                   [record_id: path.startsWith('/api/tasks/') ? ranges.task_id : '']) { data ->
            if (path == '/api/tasks') {
                require(data.items != null, 'calendar list items missing')
                def expectedId = toLong(acc.calendar_task_id)
                if (expectsFixtureTask) {
                    require(data.items.any { toLong(it.id) == expectedId },
                            "calendar list missing fixture task ${expectedId}")
                    return [record_id: expectedId]
                }
                return [record_id: '']
            } else {
                long expectedId = toLong(ranges.task_id)
                require(toLong(data.id) == expectedId, 'calendar detail id mismatch')
                require(data.name != null, 'calendar detail name missing')
                return [record_id: expectedId]
            }
        }
    }
}

def handleCustomerQuery = { String windowName, int iteration, int runSeq, String token ->
    def acc = primary.acc
    long customerId = toLong(acc.customer_id)
    def listResp = httpCall('GET', '/api/customers',
            [keyword: "C${customerId}", page: 0, size: 20], [:], null, token)
    long selectedId = 0L
    stepSample('customer-list', listResp, 'list', windowName, iteration, '', primary.uid, acc.role, [:]) { data ->
        require(data.items != null && !data.items.isEmpty(), 'customer-list items missing')
        def found = data.items.find { toLong(it.id) == customerId }
        require(found != null, "customer-list missing authorized fixture customer ${customerId}")
        selectedId = toLong(found.id)
        return [record_id: selectedId]
    }
    def detailResp = httpCall('GET', "/api/customers/${selectedId}", null, [:], null, token)
    stepSample('customer-detail', detailResp, 'detail', windowName, iteration, '', primary.uid, acc.role,
               [record_id: selectedId]) { data ->
        require(toLong(data.id) == selectedId, 'customer-detail id mismatch')
        require(data.name?.toString() == "C${customerId}", 'customer-detail fixture name mismatch')
    }
}

long lastJournalCreateStart = 0L

def handleJournal = { String windowName, int iteration, int runSeq, Map keyInfo, String token ->
    String keyText = keyInfo.key
    int userId = toInt(keyInfo.user_id)
    String day = keyInfo.business_date.toString()
    require(day == chinaToday(), "journal-cross-business-date: ${day} != ${chinaToday()}")
    require(windowName == keyInfo.key.split(':')[0] && toInt(keyInfo.key.split(':')[2]) == iteration,
            'journal key/window/iteration mismatch')
    require(toInt(keyInfo.user_id) > 0, 'journal key user id missing')
    String contentCreate = "create-${keyText}-${threadIndex}".toString()
    String contentUpdate = "update-${keyText}-${threadIndex}".toString()
    def createResp = httpCall('PUT', '/api/journals/daily', null, [:],
            [creatorId: userId, date: day, content: contentCreate], token)
    lastJournalCreateStart = toLong(createResp.started_ms)
    long journalId = 0L
    stepSample('journal-create', createResp, 'create', windowName, iteration, keyText, userId, 'journal', [:]) { data ->
        require(data.saved == true, 'journal-create saved != true')
        def journal = data.journal
        require(journal != null && journal.id != null && toLong(journal.id) > 0, 'journal-create id missing')
        journalId = toLong(journal.id)
        require(toLong(journal.creatorId) == userId, 'journal-create creator mismatch')
        require(journal.date == day, 'journal-create date mismatch')
        require(journal.content == contentCreate, 'journal-create content mismatch')
        return [record_id: journalId, content: contentCreate]
    }
    def updateResp = httpCall('PUT', '/api/journals/daily', null, [:],
            [creatorId: userId, date: day, content: contentUpdate], token)
    stepSample('journal-update', updateResp, 'update', windowName, iteration, keyText, userId, 'journal',
               [record_id: journalId]) { data ->
        require(data.saved == true, 'journal-update saved != true')
        def journal = data.journal
        require(journal != null && toLong(journal.id) == journalId, 'journal-update same-key id mismatch')
        require(toLong(journal.creatorId) == userId && journal.date == day, 'journal-update key mismatch')
        require(journal.content == contentUpdate, 'journal-update content mismatch')
        return [record_id: journalId, content: contentUpdate]
    }
    def readResp = httpCall('GET', "/api/journals/${journalId}", null, [:], null, token)
    stepSample('journal-readback', readResp, 'readback', windowName, iteration, keyText, userId, 'journal',
               [record_id: journalId]) { data ->
        require(toLong(data.id) == journalId, 'journal-readback id mismatch')
        require(toLong(data.creatorId) == userId && data.date == day, 'journal-readback key mismatch')
        require(data.content == contentUpdate, 'journal-readback content mismatch')
        return [record_id: journalId, content: contentUpdate]
    }
}

def handleReview = { String windowName, int iteration, int runSeq, String ownerToken, String reviewerToken ->
    def acc = primary.acc
    String name1 = "biz-review-${threadIndex}-${runSeq}".toString()
    String name2 = "biz-review-updated-${threadIndex}-${runSeq}".toString()
    def createResp = httpCall('POST', '/api/tasks', null, [:],
            taskBody(name1, 'review-chain-create', acc.department, [primary.uid]), ownerToken)
    long taskId = 0L
    stepSample('review-task-create', createResp, 'create', windowName, iteration, '', primary.uid, acc.role, [:]) { data ->
        def task = data.task
        require(task != null && task.id != null, 'review-create missing task/id')
        taskId = toLong(task.id)
        assertTask(task, taskId, primary.uid, toInt(acc.department), 'PENDING_REVIEW', name1, primary.uid)
        require(task.assigneeIds != null && task.assigneeIds.collect { toLong(it) }.contains(toLong(primary.uid)),
                'review-create assignee mismatch')
        return [record_id: taskId]
    }
    def eligibilityResp = httpCall('GET', "/api/tasks/${taskId}", null, [:], null, reviewerToken)
    stepSample('review-eligibility', eligibilityResp, 'read', windowName, iteration, '', reviewer.uid, reviewer.acc.role,
               [record_id: taskId]) { data ->
        assertTask(data, taskId, primary.uid, toInt(acc.department), 'PENDING_REVIEW', null, primary.uid)
        require(data.reviewEligible == true, 'reviewer not eligible for pending review')
    }
    def reviewResp = httpCall('POST', "/api/tasks/${taskId}/review", null, [:],
            [decision: 'ACCEPT'], reviewerToken)
    stepSample('review-accept', reviewResp, 'review', windowName, iteration, '', reviewer.uid, reviewer.acc.role,
               [record_id: taskId]) { data ->
        assertTask(data, taskId, primary.uid, toInt(acc.department), 'IN_PROGRESS', null, primary.uid)
    }
    def terminateResp = httpCall('POST', "/api/tasks/${taskId}/terminate", null, [:], null, ownerToken)
    stepSample('acceptance-request', terminateResp, 'terminate', windowName, iteration, '', primary.uid, acc.role,
               [record_id: taskId]) { data ->
        assertTask(data, taskId, primary.uid, toInt(acc.department), 'TO_BE_CLOSED', null, primary.uid)
    }
    def acceptanceEligibilityResp = httpCall('GET', "/api/tasks/${taskId}", null, [:], null, reviewerToken)
    stepSample('acceptance-eligibility', acceptanceEligibilityResp, 'read', windowName, iteration, '',
               reviewer.uid, reviewer.acc.role, [record_id: taskId]) { data ->
        assertTask(data, taskId, primary.uid, toInt(acc.department), 'TO_BE_CLOSED', null, primary.uid)
        require(data.reviewEligible == true, 'reviewer not eligible for acceptance')
    }
    def acceptanceReviewResp = httpCall('POST', "/api/tasks/${taskId}/review", null, [:],
            [decision: 'ACCEPT'], reviewerToken)
    stepSample('acceptance-review', acceptanceReviewResp, 'review', windowName, iteration, '',
               reviewer.uid, reviewer.acc.role, [record_id: taskId]) { data ->
        assertTask(data, taskId, primary.uid, toInt(acc.department), 'CLOSED', null, primary.uid)
        require(data.completedTime != null, 'acceptance-review completedTime missing')
    }
    def finalResp = httpCall('GET', "/api/tasks/${taskId}", null, [:], null, ownerToken)
    stepSample('final-readback', finalResp, 'readback', windowName, iteration, '', primary.uid, acc.role,
               [record_id: taskId]) { data ->
        assertTask(data, taskId, primary.uid, toInt(acc.department), 'CLOSED', null, primary.uid)
        require(data.completedTime != null, 'final-readback completedTime missing')
        require(data.assigneeIds != null && data.assigneeIds.collect { toLong(it) }.contains(toLong(primary.uid)),
                'final-readback assignee mismatch')
    }
}

if (mixedMode) {
    def stateKey = "businessMixedState_${mixedTier}".toString()
    def runStartKey = "businessMixedRunStart_${mixedTier}".toString()
    def warmupEndKey = "businessMixedWarmupEnd_${mixedTier}".toString()
    def formalEndKey = "businessMixedFormalEnd_${mixedTier}".toString()
    def readyKey = "businessMixedReady_${mixedTier}".toString()
    def failedKey = "businessMixedSetupFailed_${mixedTier}".toString()
    def abortedKey = "businessMixedAborted_${mixedTier}".toString()
    def parseState = { String raw ->
        if (!raw) throw new AssertionError('mixed-state-missing')
        return new JsonSlurperClassic().parseText(raw)
    }
    def saveState = { Map st ->
        vars.put(stateKey, JsonOutput.toJson(st))
    }
    def writeJsonFile = { File f, Object value ->
        f.parentFile?.mkdirs()
        f.setText(JsonOutput.prettyPrint(JsonOutput.toJson(value)), 'UTF-8')
    }
    def expectedThreads = {
        if (mixedThreadsProp) return mixedThreadsProp.toInteger()
        return toInt(props.get('expected_threads') ?: '1')
    }
    def mixedStop = { -> Thread.currentThread().isInterrupted() }
    def setupFailure = { String message ->
        synchronized (props) { props.put(failedKey, message) }
        throw new AssertionError(message)
    }
    def loginGate = {
        synchronized (props) {
            def gate = props.get('businessMixedLoginGate')
            if (!(gate instanceof java.util.concurrent.Semaphore)) {
                gate = new java.util.concurrent.Semaphore(32, true)
                props.put('businessMixedLoginGate', gate)
            }
            return gate
        }
    }
    def gatedLogin = { String username ->
        def gate = loginGate()
        try {
            gate.acquire()
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt()
            throw new AssertionError('mixed-login-gate-interrupted')
        }
        try {
            return login(username)
        } finally {
            gate.release()
        }
    }
    def mixedSessionSetup = {
        def setupStarted = nowMs()
        long primaryUid = 0L
        long reviewerUid = 0L
        def tokens = [:]
        try {
            primary = pickEmployee(threadIndex)
            primaryUid = toLong(primary.uid)
            def head = businessAccounts.find {
                it.acc.role == 'head' && toInt(it.acc.department) == toInt(primary.acc.department)
            }
            require(head != null, "reviewer head missing for department ${primary.acc.department}")
            head.username = "perf${head.uid}"
            reviewer = head
            reviewerUid = toLong(reviewer.uid)
            tokens.primary = gatedLogin("perf${primary.uid}")
            tokens.reviewer = gatedLogin(reviewer.username)
            def journalTokenMap = [:]
            ['warmup', 'sample'].each { String win ->
                journalKeys[win].keySet().sort().each { Integer iter ->
                    def k = journalKeys[win][iter]
                    journalTokenMap[k.key] = gatedLogin(k.username)
                }
            }
            tokens.journal = journalTokenMap
        } catch (Throwable ex) {
            setupFailure('mixed-session-setup-failed:' + safeError(ex))
        }
        def readyMs = nowMs()
        def state = [primaryUid: primaryUid, reviewerUid: reviewerUid,
                     primaryToken: tokens.primary, reviewerToken: tokens.reviewer,
                     journalTokens: tokens.journal ?: [:],
                     lastJournalCreateStart: 0L,
                     usedBuckets: [warmup: [], sample: []], runSeq: 0]
        saveState(state)
        def readyFile = new File(stateDir, "business-mixed-${mixedTier}-thread-${threadIndex}.json")
        writeJsonFile(readyFile, [tier: toInt(mixedTier), thread: threadIndex,
                                  setup_started_ms: setupStarted, ready_ms: readyMs,
                                  primary_uid: primaryUid, reviewer_uid: reviewerUid,
                                  journal_key_count: (tokens.journal ?: [:]).size()])
        int expected = expectedThreads()
        synchronized (props) {
            int count = toInt(props.get(readyKey) ?: '0') + 1
            props.put(readyKey, String.valueOf(count))
        }
        long deadline = nowMs() + 600000L
        while (true) {
            if (mixedStop()) setupFailure('mixed-session-barrier-interrupted')
            def failed = props.get(failedKey)
            if (failed) throw new AssertionError('mixed-session-setup-failed:' + failed)
            boolean coordinator = false
            boolean alreadyStarted = false
            synchronized (props) {
                def existing = props.get(runStartKey)
                if (existing != null && existing.toString().trim()) {
                    alreadyStarted = true
                } else if (toInt(props.get(readyKey) ?: '0') >= expected) {
                    coordinator = true
                }
            }
            if (alreadyStarted) return
            if (coordinator) {
                def readyList = []
                for (int t = 0; t < expected; t++) {
                    def rf = new File(stateDir, "business-mixed-${mixedTier}-thread-${t}.json")
                    require(rf.exists(), "missing mixed ready metadata: ${rf.name}")
                    def meta = new JsonSlurperClassic().parseText(rf.getText('UTF-8'))
                    require(toInt(meta.thread) == t, "mixed ready thread mismatch: ${t}")
                    require(toLong(meta.ready_ms) <= nowMs(), "mixed ready time in future: ${t}")
                    readyList << meta
                }
                int warmupSec = toInt(warmupSeconds)
                int sampleSec = toInt(sampleSeconds)
                long runStart = nowMs()
                long warmupEnd = runStart + warmupSec * 1000L
                long formalEnd = warmupEnd + sampleSec * 1000L
                synchronized (props) {
                    if (props.get(runStartKey) == null) {
                        props.put(runStartKey, String.valueOf(runStart))
                        props.put(warmupEndKey, String.valueOf(warmupEnd))
                        props.put(formalEndKey, String.valueOf(formalEnd))
                        writeJsonFile(new File(stateDir, "business-mixed-${mixedTier}-window.json"),
                                [tier: toInt(mixedTier), threads: expected,
                                 warmup_seconds: warmupSec, sample_seconds: sampleSec,
                                 run_start: runStart, warmup_end: warmupEnd, formal_end: formalEnd,
                                 ready: readyList.sort { a, b -> toInt(a.thread) <=> toInt(b.thread) }])
                    }
                }
                return
            }
            if (nowMs() >= deadline) setupFailure('mixed-session-barrier-timeout')
            try {
                Thread.sleep(50L)
            } catch (InterruptedException iex) {
                setupFailure('mixed-session-barrier-interrupted')
            }
        }
    }
    def mixedRunRound = {
        if (mixedStop() || props.get('perfAborted') == 'true' || props.get(abortedKey) == 'true') {
            SampleResult.setIgnore()
            return
        }
        def phase = mixedPhase
        require(phase == 'warmup' || phase == 'sample', "mixed-phase-invalid: ${phase}")
        long runStart = toLong(props.get(runStartKey) ?: '0')
        long warmupEnd = toLong(props.get(warmupEndKey) ?: '0')
        long formalEnd = toLong(props.get(formalEndKey) ?: '0')
        long phaseStart = phase == 'warmup' ? runStart : warmupEnd
        long phaseEnd = phase == 'warmup' ? warmupEnd : formalEnd
        long now = nowMs()
        if (runStart <= 0 || formalEnd <= phaseStart || now < phaseStart || now >= phaseEnd) {
            SampleResult.setIgnore()
            return
        }
        if (chinaToday() != businessDate) {
            props.put(abortedKey, 'true')
            throw new AssertionError("cross-business-date: manifest=${businessDate} now=${chinaToday()}")
        }
        def state = parseState(vars.get(stateKey))
        primary = pickEmployee(threadIndex)
        require(toLong(primary.uid) == toLong(state.primaryUid), 'mixed-primary-mismatch')
        def head = businessAccounts.find {
            it.acc.role == 'head' && toInt(it.acc.department) == toInt(primary.acc.department)
        }
        require(head != null && toLong(head.uid) == toLong(state.reviewerUid), 'mixed-reviewer-mismatch')
        head.username = "perf${head.uid}"
        reviewer = head
        String pToken = state.primaryToken.toString()
        String rToken = state.reviewerToken.toString()
        def usedBuckets = [warmup: (state.usedBuckets?.warmup ?: []) as List,
                           sample: (state.usedBuckets?.sample ?: []) as List]
        long mixedLastCreate = toLong(state.lastJournalCreateStart ?: 0L)
        int runSeq = toInt(state.runSeq ?: 0)
        int bucket = ((now - phaseStart) / 60000L) as int
        def keysForWindow = journalKeys[phase] ?: [:]
        boolean bucketUsed = usedBuckets[phase].contains(bucket)
        boolean journalCooldown = mixedLastCreate > 0L && now < mixedLastCreate + 60000L
        boolean journalExecutable = bucket >= 0 && bucket < keysForWindow.size() &&
                keysForWindow.containsKey(bucket) && !bucketUsed && !journalCooldown
        def candidates = scenarios.findAll { it != 'journal-write' || journalExecutable }
        require(candidates, 'mixed-no-executable-candidate')
        def rng = java.util.concurrent.ThreadLocalRandom.current()
        String selected = candidates[rng.nextInt(candidates.size())]
        activeScenario = selected
        mixedActive = true
        int iterationValue = selected == 'journal-write' ? bucket : runSeq
        Map journalKeyInfo = selected == 'journal-write' ? keysForWindow[bucket] : null
        String journalToken = selected == 'journal-write' ? state.journalTokens?.get(journalKeyInfo?.key) : null
        if (selected == 'journal-write') {
            usedBuckets[phase].add(bucket)
            state.usedBuckets = usedBuckets
            saveState(state)
        }
        long chainStart = nowMs()
        boolean chainSuccess = false
        String chainError = ''
        boolean stopped = false
        try {
            if (selected == 'journal-write') {
                lastJournalCreateStart = mixedLastCreate
            }
            if (selected == 'task-query') {
                handleTaskQuery(phase, iterationValue, runSeq, pToken)
            } else if (selected == 'task-write') {
                handleTaskWrite(phase, iterationValue, runSeq, pToken)
            } else if (selected == 'task-calendar-browse') {
                handleTaskCalendar(phase, iterationValue, runSeq, pToken)
            } else if (selected == 'journal-write') {
                handleJournal(phase, bucket, runSeq, journalKeyInfo, journalToken)
            } else if (selected == 'customer-query') {
                handleCustomerQuery(phase, iterationValue, runSeq, pToken)
            } else if (selected == 'task-review-and-acceptance') {
                handleReview(phase, iterationValue, runSeq, pToken, rToken)
            }
            chainSuccess = true
        } catch (Throwable ex) {
            chainError = safeError(ex)
            if (chainError == 'stopped' || mixedStop()) {
                stopped = true
                chainError = 'stopped'
            }
        }
        long chainEnd = nowMs()
        if (selected == 'journal-write') {
            mixedLastCreate = lastJournalCreateStart
        }
        int rowUserId = selected == 'journal-write' ? toInt(journalKeyInfo.user_id) : toInt(primary.uid)
        String rowRole = selected == 'journal-write' ? 'journal' : (primary.acc.role ?: '')
        String rowKey = selected == 'journal-write' ? journalKeyInfo.key : ''
        if (!stopped || chainSuccess) {
            writeRow([scenario: activeScenario, window: phase, sample_type: 'chain', step: 'chain',
                      iteration: iterationValue, key: rowKey, business_date: businessDate,
                      user_id: rowUserId, role: rowRole, operation: 'chain',
                      code: chainSuccess ? 200 : 0, success: chainSuccess,
                      elapsed_ms: Math.max(0L, chainEnd - chainStart),
                      started_ms: chainStart, ended_ms: chainEnd,
                      error: chainSuccess ? '' : 'failed-step:' + chainError])
        }
        if (stopped) {
            props.put(abortedKey, 'true')
            SampleResult.setIgnore()
            return
        }
        state.runSeq = runSeq + 1
        state.lastJournalCreateStart = mixedLastCreate
        state.usedBuckets = usedBuckets
        saveState(state)
        SampleResult.setSampleLabel("business-chain:${activeScenario}")
        SampleResult.setResponseCode(chainSuccess ? '200' : '500')
        SampleResult.setResponseMessage(chainSuccess ? 'OK' : 'failed-step')
        SampleResult.setResponseData(chainSuccess ? 'OK' : ('failed-step:' + chainError), 'UTF-8')
        SampleResult.setDataType(org.apache.jmeter.samplers.SampleResult.TEXT)
        SampleResult.setSuccessful(chainSuccess)
        if (!chainSuccess) {
            if (chainError.startsWith('journal-') || chainError.startsWith('cross-business-date') ||
                    chainError.startsWith('business-date-mismatch')) {
                props.put(abortedKey, 'true')
                throw new AssertionError(chainError)
            }
        }
        if (mixedStop()) {
            props.put(abortedKey, 'true')
            SampleResult.setIgnore()
        }
    }
    try {
        if (mixedPhase == 'setup') {
            mixedSessionSetup()
            SampleResult.setSampleLabel("business-session-setup:${mixedTier}")
            SampleResult.setSuccessful(true)
            SampleResult.setResponseCode('200')
            SampleResult.setResponseMessage('OK')
            SampleResult.setIgnore()
        } else {
            mixedRunRound()
        }
    } catch (Throwable ex) {
        def message = safeError(ex)
        props.put(abortedKey, 'true')
        SampleResult.setSampleLabel("business-${mixedPhase}:${mixedTier}")
        SampleResult.setSuccessful(false)
        SampleResult.setResponseCode('500')
        SampleResult.setResponseMessage(message)
        SampleResult.setResponseData(message, 'UTF-8')
        throw new AssertionError(message)
    } finally {
        if (captureWriter != null) {
            try {
                captureWriter.flush()
                captureWriter.close()
            } catch (Throwable ignoredClose) {}
            captureWriter = null
        }
    }
} else {
def fatalError = null
def anyFailure = false
long runStart = 0L
try {
    ensureWriter()
    // 预登录业务会话；日志链预登录本线程全部键账号，均不计入业务流程计时。
    String primaryToken = null
    String reviewerToken = null
    def journalTokens = [:]
    if (scenario == 'journal-write') {
        ['warmup', 'sample'].each { String win ->
            journalKeys[win].keySet().sort().each { Integer iter ->
                def k = journalKeys[win][iter]
                journalTokens[k.key] = login(k.username)
            }
        }
    } else {
        primaryToken = login(primaryUsername)
        if (scenario == 'task-review-and-acceptance') {
            reviewerToken = login(reviewer.username)
        }
    }
    waitForAllThreads()
    runStart = computeWindowStart()
    long warmupMs = warmupSeconds * 1000L
    long sampleMs = sampleSeconds * 1000L
    long warmupEnd = runStart + warmupMs
    long runEnd = warmupEnd + sampleMs
    if (nowMs() >= runEnd) {
        throw new AssertionError('run-window-already-expired')
    }
    def usedJournalBuckets = new HashSet()
    int runSeq = 0
    long paceMs = (props.get('pace_ms', scenario in ['task-query', 'task-calendar-browse', 'customer-query'] ? '1000' : '2000')).toString().toLong()
    while (true) {
        long now = nowMs()
        if (now >= runEnd) break
        if (chinaToday() != businessDate) {
            throw new AssertionError("cross-business-date: manifest=${businessDate} now=${chinaToday()}")
        }
        String windowName = now < warmupEnd ? 'warmup' : 'sample'
        long windowStart = windowName == 'warmup' ? runStart : warmupEnd
        long windowEnd = windowName == 'warmup' ? warmupEnd : runEnd
        int logIteration = 0
        if (scenario == 'journal-write') {
            int bucket = ((now - windowStart) / 60000L) as int
            def keysForWindow = journalKeys[windowName]
            if (bucket >= keysForWindow.size()) {
                throw new AssertionError("journal-key-pool-exhausted: ${windowName}:${threadIndex}:${bucket}")
            }
            def usedKey = "${windowName}:${bucket}".toString()
            if (usedJournalBuckets.contains(usedKey)) {
                long nextBoundary = windowStart + (bucket + 1) * 60000L
                long sleepUntil = Math.min(nextBoundary, runEnd)
                if (sleepUntil > nowMs()) {
                    Thread.sleep(Math.min(sleepUntil - nowMs(), 1000L))
                }
                continue
            }
            long earliestStart = lastJournalCreateStart + 60000L
            if (lastJournalCreateStart > 0L && now < earliestStart) {
                Thread.sleep(Math.min(earliestStart - now, 1000L))
                continue
            }
            usedJournalBuckets.add(usedKey)
            logIteration = bucket
        }
        long chainStart = nowMs()
        int iterationValue = scenario == 'journal-write' ? logIteration : runSeq
        try {
            if (scenario == 'task-query') {
                handleTaskQuery(windowName, iterationValue, runSeq, primaryToken)
            } else if (scenario == 'task-write') {
                handleTaskWrite(windowName, iterationValue, runSeq, primaryToken)
            } else if (scenario == 'task-calendar-browse') {
                handleTaskCalendar(windowName, iterationValue, runSeq, primaryToken)
            } else if (scenario == 'journal-write') {
                def keyInfo = journalKeys[windowName][logIteration]
                handleJournal(windowName, iterationValue, runSeq, keyInfo,
                        journalTokens[keyInfo.key])
            } else if (scenario == 'customer-query') {
                handleCustomerQuery(windowName, iterationValue, runSeq, primaryToken)
            } else if (scenario == 'task-review-and-acceptance') {
                handleReview(windowName, iterationValue, runSeq, primaryToken, reviewerToken)
            }
            long chainEnd = nowMs()
            writeRow([window: windowName, sample_type: 'chain', step: 'chain', iteration: iterationValue,
                      key: scenario == 'journal-write' ? journalKeys[windowName][logIteration].key : '',
                      business_date: businessDate,
                      user_id: primary?.uid ?: (scenario == 'journal-write' ? journalKeys[windowName][logIteration].user_id : ''),
                      role: primary?.acc?.role ?: (scenario == 'journal-write' ? 'journal' : ''),
                      operation: 'chain', code: 200, success: true,
                      elapsed_ms: Math.max(0L, chainEnd - chainStart),
                      started_ms: chainStart, ended_ms: chainEnd, error: ''])
        } catch (Throwable ex) {
            anyFailure = true
            long chainEnd = nowMs()
            String message = safeError(ex)
            writeRow([window: windowName, sample_type: 'chain', step: 'chain', iteration: iterationValue,
                      key: scenario == 'journal-write' ? journalKeys[windowName][logIteration].key : '',
                      business_date: businessDate,
                      user_id: primary?.uid ?: (scenario == 'journal-write' ? journalKeys[windowName][logIteration].user_id : ''),
                      role: primary?.acc?.role ?: (scenario == 'journal-write' ? 'journal' : ''),
                      operation: 'chain', code: 0, success: false,
                      elapsed_ms: Math.max(0L, chainEnd - chainStart),
                      started_ms: chainStart, ended_ms: chainEnd,
                      error: 'failed-step:' + message])
            if (message == 'stopped' || Thread.currentThread().isInterrupted() ||
                    message.startsWith('journal-') || message.startsWith('cross-business-date') ||
                    message.startsWith('business-date-mismatch')) {
                fatalError = message
                break
            }
        }
        runSeq++
        if (props.get("iterations", "0").toString() == "1") break
        if (scenario == 'journal-write') {
            // 立即回到循环顶部，按 60 秒桶边界等待下一轮。
            continue
        }
        long elapsedRound = nowMs() - chainStart
        long remainingPause = Math.max(0L, paceMs - elapsedRound)
        if (remainingPause > 0) {
            long sleepUntil = Math.min(nowMs() + remainingPause, runEnd)
            if (sleepUntil > nowMs()) Thread.sleep(Math.min(sleepUntil - nowMs(), 1000L))
        } else {
            Thread.sleep(10L)
        }
    }
} catch (Throwable ex) {
    fatalError = safeError(ex)
    anyFailure = true
} finally {
    if (captureWriter != null) {
        try { captureWriter.flush(); captureWriter.close() } catch (Exception ignoredClose) {}
    }
    if (stateDir) {
        try {
            def metaFile = new File(stateDir, "business-${scenario}-${threadIndex}.json")
            metaFile.parentFile.mkdirs()
            metaFile.setText(JsonOutput.prettyPrint(JsonOutput.toJson([
                    scenario: scenario, thread: threadIndex, run_start_ms: runStart,
                    warmup_seconds: warmupSeconds, sample_seconds: sampleSeconds,
                    fatal_error: fatalError ?: '', failed: anyFailure
            ])), 'UTF-8')
        } catch (Exception ignoredMeta) {}
    }
}
SampleResult.setSuccessful(!anyFailure && fatalError == null)
SampleResult.setResponseCode(fatalError ? '500' : '200')
SampleResult.setResponseMessage(fatalError ?: (anyFailure ? 'failed-step' : 'OK'))
SampleResult.setResponseData(fatalError ?: (anyFailure ? 'failed-step' : 'OK'), 'UTF-8')
if (fatalError != null) {
    throw new AssertionError(fatalError)
}
}
