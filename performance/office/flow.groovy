import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import java.net.URLEncoder
import java.net.HttpURLConnection
import java.net.Proxy
import java.net.SocketTimeoutException
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.net.http.HttpTimeoutException
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.time.Duration
import java.time.Instant
import java.time.temporal.ChronoUnit

// Shared JSR223 sampler body for performance/auth-tasks.jmx. Each JMeter
// sampler is named after the test-plan check it records. All credentials come
// from the environment and are never written to captures or state files.

def label = ctx.getCurrentSampler().getName()
def baseUrl = props.get('baseUrl', 'http://127.0.0.1:18080')
def window = props.get('window', label)
def captureDir = props.get('captureDir')
def stateDir = props.get('stateDir')
def manifestFile = props.get('manifestFile')
def threadGroupName = ctx.getThreadGroup()?.getName() ?: ''
def groupSettings = [
        'notifications-trigger': [range: '60000:60000'],
        'notifications-list': [range: '30000:60000'],
        'notification-unread-count': [range: '30000:60000'],
        'notifications-detail': [range: '60000:60000'],
        'notification-read': [uid: 'read-probe', range: '60000:60000'],
        'founder-observer': [uid: 'founder', range: '10000:10000'],
        'mixed-calendar': [range: '15000:15000'],
        'mixed-journal': [range: '60000:60000', min: '30000', max: '540000'],
]
def resolveGroupConfig = { String name ->
    if (groupSettings.containsKey(name)) return groupSettings[name]
    if (name.startsWith('通知与日志') || name.startsWith('通知恢复')) {
        return groupSettings['notifications-trigger']
    }
    if (name.startsWith('通知标记已读')) return groupSettings['notification-read']
    [:]
}
def groupConfig = resolveGroupConfig(threadGroupName)
def samplerUid = ctx.getCurrentSampler().getPropertyAsString('perfUid')?.trim()
if (samplerUid == 'founder') groupConfig = groupSettings['founder-observer']
def uidOverride = samplerUid ?: props.get('uid')
def uid = (uidOverride && !(uidOverride in ['founder', 'read-probe'])) ? uidOverride.toInteger() : null
def password = System.getenv('PERF_PASSWORD') ?: props.get('perfPassword')
def reuseSession = (props.get('reuse_session', 'false') == 'true')

def fail = { String message -> throw new AssertionError(message) }
def classifyError = { AssertionError ex ->
    def m = ex.message
    (m?.startsWith('http-') || m?.startsWith('business-') || m == 'transport' || m == 'timeout') ? m : 'assertion'
}
def require = { boolean ok, String message -> if (!ok) fail(message) }

def getClient = {
    def client = vars.getObject('perfClient')
    if (client == null) {
        client = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(10))
                .followRedirects(HttpClient.Redirect.NEVER)
                .version(HttpClient.Version.HTTP_1_1)
                .build()
        vars.putObject('perfClient', client)
    }
    client
}

def sinkFile = { ->
    def configured = props.get('pushSink')
    if (!configured) {
        def out = props.get('guiOutDir')
        configured = out ? out + '/push-sink.jsonl' : ''
    }
    return new File(configured)
}

def getManifest = {
    if (!manifestFile) return [:]
    // The fixture is read-only; share it across workers instead of parsing a copy per thread.
    synchronized (props) {
        def key = 'perfManifest:' + manifestFile
        def manifest = props.get(key)
        if (manifest == null) {
            manifest = new groovy.json.JsonSlurperClassic().parse(new File(manifestFile))
            props.put(key, manifest)
        }
        manifest
    }
}

if (uid == null) {
    if (uidOverride == 'founder' || groupConfig.uid == 'founder') {
        uid = (getManifest().founder_id ?: 51) as int
    } else if (uidOverride == 'read-probe' || groupConfig.uid == 'read-probe') {
        uid = (getManifest().read_probe_id ?: 52) as int
    } else {
        uid = ctx.getThreadNum() + 1
    }
}

def unifiedOfficeGroup = threadGroupName.startsWith('通知与日志') || threadGroupName.startsWith('通知恢复')
def founderObserver = (uidOverride == 'founder') || (groupConfig.uid == 'founder')

def account = { getManifest().accounts[uid.toString()] }

def stateFile = { -> new File(stateDir, "state-${uid}.json") }
def indexStateFile = { -> new File(stateDir, 'index-state.json') }

def readState = { File file ->
    if (!file.exists()) return [:]
    new JsonSlurper().parse(file) as Map
}
def writeState = { File file, Map state ->
    file.parentFile.mkdirs()
    file.setText(JsonOutput.prettyPrint(JsonOutput.toJson(state)), 'UTF-8')
}

def encodeParams = { params ->
    if (params == null) return ''
    def pairs = []
    if (params instanceof Map) {
        params.each { k, v ->
            if (v instanceof Collection) v.each { item -> pairs << [k, item] }
            else pairs << [k, v]
        }
    } else {
        pairs = params
    }
    pairs.collect { pair ->
        URLEncoder.encode(pair[0].toString(), 'UTF-8') + '=' +
                URLEncoder.encode(pair[1].toString(), 'UTF-8')
    }.join('&')
}

def request = { String method, String path, params, Map headers, Object body ->
    def url = baseUrl + path
    def qs = encodeParams(params)
    if (qs) url += '?' + qs
    long start = System.nanoTime()
    long startMs = System.currentTimeMillis()
    HttpURLConnection conn = null
    try {
        conn = (HttpURLConnection) new URL(url).openConnection(Proxy.NO_PROXY)
        conn.setRequestMethod(method)
        conn.setConnectTimeout(10000)
        conn.setReadTimeout(30000)
        conn.setUseCaches(false)
        conn.setInstanceFollowRedirects(false)
        conn.setRequestProperty('Connection', 'close')
        headers.each { k, v -> if (v != null) conn.setRequestProperty(k.toString(), v.toString()) }
        def token = vars.get('token')
        if (token && !headers.containsKey('Authorization')) {
            conn.setRequestProperty('Authorization', 'Bearer ' + token)
        }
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
        def h = [:]
        conn.getHeaderFields().each { k, v -> if (k != null && v != null && !v.isEmpty()) h[k.toLowerCase()] = v[0] }
        return [code: code, body: text, headers: h,
                elapsed: (System.nanoTime() - start) / 1_000_000, startMs: startMs]
    } catch (SocketTimeoutException ex) {
        return [code: 0, body: '', headers: [:], elapsed: (System.nanoTime() - start) / 1_000_000,
                startMs: startMs, timeout: true]
    } catch (Exception ex) {
        log.warn("loadtest request failed method={} path={} {}: {}", method, path,
                ex.getClass().getSimpleName(), ex.getMessage())
        return [code: 0, body: '', headers: [:], elapsed: (System.nanoTime() - start) / 1_000_000,
                startMs: startMs, failure: ex.getClass().getSimpleName() + ':' + ex.getMessage()]
    } finally {
        if (conn != null) try { conn.disconnect() } catch (Exception ignoredClose) {}
    }
}

def parseBody = { response ->
    if (response.code == 304) return null
    try {
        return new JsonSlurper().parseText(response.body)
    } catch (Exception ex) {
        return null
    }
}

def controlResponse = { response ->
    if (response.timeout) fail('timeout')
    if (response.failure) fail('transport')
    if (response.code != 200) fail('http-' + response.code)
    def body = parseBody(response)
    if (body == null) fail('assertion')
    body
}

def okResponse = { response, Map data ->
    if (response.timeout) fail('timeout')
    if (response.failure) fail('transport')
    if (response.code != 200) fail('http-' + response.code)
    if (data == null) fail('assertion')
    if (data.success != true) fail('business-' + (data.error?.code ?: 'unknown'))
    data.data
}

def sha256 = { String text ->
    MessageDigest.getInstance('SHA-256').digest(text.getBytes(StandardCharsets.UTF_8)).encodeHex().toString()
}

def loginRaw = { int accountUid ->
    require(password != null && !password.isEmpty(), 'PERF_PASSWORD missing')
    vars.remove('token')
    def response = request('POST', '/api/auth/login', null, [:], [username: "perf${accountUid}", password: password])
    def data = okResponse(response, parseBody(response))
    require(data.token != null && data.token.toString(), 'login token missing')
    vars.put('token', data.token.toString())
    [token: data.token.toString(), response: response]
}

def defaultParams = { -> [[page: 0, size: getManifest().page_size as int]] }
def taskPageParams = { int page, int size -> [page: page, size: size] }
def calendarParams = { ->
    def m = getManifest()
    [['status', 'IN_PROGRESS'], ['status', 'TO_BE_CLOSED'], ['status', 'CLOSED'],
     ['associatedOnly', 'true'], ['page', '0'], ['size', '100'],
     ['rangeStart', m.month_start], ['rangeEnd', m.month_end]]
}

def csvRow = { String sampleLabel, Map info ->
    if (!captureDir) return
    def groupName = ctx.getThreadGroup().getName().replaceAll('[^A-Za-z0-9_-]', '_')
    def path = new File(captureDir, "samples-${uid}-${groupName}.csv")
    def writer = vars.getObject('perfCsvWriter')
    if (writer == null) {
        path.parentFile.mkdirs()
        boolean fresh = !path.exists() || path.length() == 0
        writer = new PrintWriter(new java.io.FileWriter(path, true), true)
        if (fresh) writer.println('window,batch,utc_ms,elapsed_ms,label,uid,role,query,page,mode,code,error,etag')
        vars.putObject('perfCsvWriter', writer)
    }
    def esc = { Object v ->
        def text = v == null ? '' : v.toString()
        text.contains(',') || text.contains('"') || text.contains('\n')
                ? '"' + text.replace('"', '""') + '"' : text
    }
    writer.println([window, info.batch ?: '', info.utc_ms, info.elapsed_ms, sampleLabel, uid,
                    info.role ?: '', info.query ?: '', info.page ?: '', info.mode ?: '',
                    info.code ?: '', info.error ?: '', info.etag ?: ''].collect(esc).join(','))
}

def finish = { String sampleLabel, Map response, String error, Map fields = [:] ->
    if (response?.timeout) error = error ?: 'timeout'
    if (response?.failure) error = error ?: 'transport'
    boolean hasHttp = response != null && response.startMs != null
    if (!hasHttp && !error) {
        SampleResult.setIgnore()
        return
    }
    long realStart = hasHttp ? (response.startMs as long) : System.currentTimeMillis()
    long elapsedMs = hasHttp ? Math.max(0L, Math.round((response.elapsed ?: 0) as double)) : 0L
    long idle = Math.max(0L, realStart - SampleResult.getStartTime())
    SampleResult.setIdleTime(idle)
    SampleResult.setTimeStamp(realStart)
    SampleResult.setEndTime(realStart + elapsedMs)
    SampleResult.setResponseCode(response?.code ? response.code.toString() : '0')
    SampleResult.setResponseMessage(error ? error : 'OK')
    SampleResult.setResponseData(error ? error : 'OK', 'UTF-8')
    if (error) {
        SampleResult.setSuccessful(false)
    } else {
        SampleResult.setSuccessful(true)
    }
    csvRow(sampleLabel, [batch: fields.batch ?: '', utc_ms: realStart + elapsedMs, elapsed_ms: hasHttp ? response.elapsed : 0,
                         role: account().role, query: fields.query ?: sampleLabel,
                         page: fields.page, mode: fields.mode ?: 'ordinary',
                         code: response?.code, error: error ?: '',
                         etag: response?.headers?.get('etag')])
}

def assertIds = { List items, List expected, String what ->
    require(items != null && items.size() == expected.size(),
            "${what}: items=${items?.size()} expected=${expected.size()}")
    def actual = items.collect { it.id as long }
    require(actual == expected.collect { it as long }, "${what}: order mismatch")
}

try {
    Map fields = [mode: 'ordinary']
    Map response = null
    String error = null
    switch (label) {
        case 'session-setup': {
            fields.query = 'session'
            if (props.get('indexMode')) {
                response = [code: 200, body: '', headers: [:], elapsed: 0]
                fields.mode = 'warm'
                finish(label, response, null, fields)
                return
            }
            // Deterministic pacing and staggered login start BEFORE authentication so
            // many virtual users do not stampede the app/Tomcat at once. periodMs is
            // always set so a failed login cannot turn the action loop into a busy spin.
            def warmupOverride = props.get('warmup_period_ms')
            vars.put('warmupPeriodMs', String.valueOf(warmupOverride ?: '2000'))
            def recoveryGroup = threadGroupName.startsWith('通知恢复')
            if (unifiedOfficeGroup && !founderObserver) {
                long minDelay = (props.get('offsetMinMs') ?: '30000').toLong()
                long maxDelay = (props.get('offsetMaxMs') ?: (recoveryGroup ? '540000' : '480000')).toLong()
                long h = ((uid.toLong() * 2654435761L) & 0x7fffffffL)
                long journalDelay = minDelay + (h % (maxDelay - minDelay + 1L))
                long calendarPeriod = (props.get('calendarPeriodMs') ?: '15000').toLong()
                long journalTick = (journalDelay + calendarPeriod - 1L).intdiv(calendarPeriod)
                if (journalTick < 1L) journalTick = 1L
                vars.put('mixedJournalDelayMs', journalDelay.toString())
                vars.put('mixedJournalTick', journalTick.toString())
                vars.put('calendarPeriodMs', calendarPeriod.toString())
                vars.put('formalTick', '0')
                vars.put('notifyDue', 'false')
                vars.put('journalDue', 'false')
                vars.put('mixedJournalDone', 'false')
            }
            try {
                def override = warmupOverride ?: ((recoveryGroup && !founderObserver) ? '1000' : null)
                def spec = override ?: props.get('staggerRange') ?: groupConfig.range
                if (spec) {
                    long minP, maxP
                    if (spec.toString().contains(':')) {
                        def parts = spec.toString().split(':')
                        minP = parts[0].toLong()
                        maxP = parts[1].toLong()
                    } else {
                        minP = spec.toString().toLong()
                        maxP = minP
                    }
                    long h = ((uid.toLong() * 2654435761L) & 0x7fffffffL)
                    long period = minP == maxP ? minP : minP + (h % (maxP - minP + 1L))
                    vars.put('periodMs', period.toString())
                    long delay
                    if (threadGroupName == 'mixed-journal') {
                        long sleepMin = (props.get('offsetMinMs') ?: groupConfig.min ?: '0').toLong()
                        long sleepMax = (props.get('offsetMaxMs') ?: groupConfig.max ?: '540000').toLong()
                        delay = sleepMin + (h % (sleepMax - sleepMin + 1L))
                    } else if (override) {
                        delay = h % 30000L
                    } else {
                        delay = h % Math.max(1L, period)
                    }
                    if (delay > 0) Thread.sleep(delay)
                } else {
                    vars.put('periodMs', '60000')
                }
            } catch (Exception ignoredSleep) {
                if (vars.get('periodMs') == null) vars.put('periodMs', '60000')
            }
            if (reuseSession) {
                def state = readState(stateFile())
                def token = state.token
                if (token) {
                    vars.put('token', token.toString())
                    response = [code: 200, body: '', headers: [:], elapsed: 0]
                } else {
                    error = 'assertion'
                }
            } else {
                try {
                    def login = loginRaw(uid)
                    if (props.get('persist_state', 'false') == 'true') {
                        writeState(stateFile(), [token: login.token])
                    }
                    response = login.response
                } catch (Exception ex) {
                    error = ex instanceof AssertionError ? 'assertion' : 'transport'
                }
            }
            fields.mode = reuseSession ? 'reuse-session' : 'login'
            finish(label, response, error, fields)
            return
        }
        case 'login-batch': {
            fields.query = 'auth/login'
            def prevBatch = vars.get('loginBatch')
            def batchNo = prevBatch == null ? 1 : (prevBatch as int) + 1
            vars.put('loginBatch', batchNo.toString())
            fields.batch = batchNo
            try {
                def login = loginRaw(uid)
                response = login.response
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'auth-me-probe': {
            fields.query = 'auth/me'
            fields.batch = vars.get('loginBatch') ?: ''
            response = request('GET', '/api/auth/me', null, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.user?.userId == uid, 'identity userId mismatch')
                require(data.user?.username == "perf${uid}", 'identity username mismatch')
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-default':
        case 'task-filter':
        case 'task-deep': {
            def acc = account()
            Map params
            List expected
            int pageNo = 0
            if (label == 'task-filter') {
                params = [page: 0, size: 20, keyword: 'PERFMATCH', mineOnly: 'true']
                expected = (acc.filter_ids.collect { it as long } as List).subList(0, 20)
                fields.mode = 'ordinary'
            } else if (label == 'task-deep') {
                pageNo = acc.deep_page as int
                params = taskPageParams(pageNo, 20)
                expected = acc.deep_ids.collect { it as long } as List
            } else {
                params = taskPageParams(0, 20)
                expected = (acc.default_ids.collect { it as long } as List).subList(0, 20)
            }
            fields.page = pageNo
            response = request('GET', '/api/tasks', params, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                int expectedTotal = label == 'task-filter' ? acc.filter_ids.size() : acc.default_ids.size()
                require(data.total == expectedTotal, "total ${data.total} != ${expectedTotal}")
                require(data.page == pageNo, "page ${data.page} != ${pageNo}")
                require(data.items?.size() == 20, 'items size')
                assertIds(data.items, expected, label)
                require(data.last == (label == 'task-deep'), 'last mismatch')
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-full': {
            def acc = account()
            def params = taskPageParams(0, 20)
            response = request('GET', '/api/tasks', params, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.total == acc.default_ids.size(), 'total mismatch')
                require(data.items?.size() == 20, 'items size')
                assertIds(data.items, (acc.default_ids.collect { it as long } as List).subList(0, 20), 'task-full')
                def etag = response.headers.get('etag')
                require(etag != null && etag.toString(), 'etag missing')
                def state = readState(stateFile())
                state.task_etag = etag
                state.task_body_hash = sha256(response.body)
                state.task_total = data.total
                writeState(stateFile(), state)
                vars.putObject('taskBody', response.body)
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-stable-early': {
            fields.mode = 'stable'
            def state = readState(stateFile())
            def etag = state.task_etag
            response = request('GET', '/api/tasks', taskPageParams(0, 20),
                    etag ? ['If-None-Match': etag.toString()] : [:], null)
            try {
                if (response.code != 304) fail('http-' + response.code)
                require(etag != null, 'missing saved etag')
                require((response.headers.get('etag') ?: '') == etag.toString(), 'etag changed')
                require(!response.body, '304 body not empty')
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-full': {
            def acc = account()
            response = request('GET', '/api/tasks', calendarParams(), [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.total == 24, "calendar total ${data.total}")
                require(data.last == true, 'calendar last')
                require(data.page == 0, 'calendar page')
                assertIds(data.items, acc.calendar_ids.collect { it as long } as List, 'task-calendar-full')
                def etag = response.headers.get('etag')
                require(etag != null && etag.toString(), 'calendar etag missing')
                vars.put('calendarEtag', etag.toString())
                vars.put('calendarBodyHash', sha256(response.body))
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-stable': {
            fields.mode = 'stable'
            def acc = account()
            def savedEtag = vars.get('calendarEtag')
            def savedHash = vars.get('calendarBodyHash')
            response = request('GET', '/api/tasks', calendarParams(),
                    savedEtag ? ['If-None-Match': savedEtag.toString()] : [:], null)
            try {
                if (response.code == 304) {
                    require(savedEtag != null, '304 without saved calendar etag')
                    require((response.headers.get('etag') ?: '') == savedEtag.toString(), 'calendar etag changed')
                    require(!response.body, '304 calendar body not empty')
                } else if (response.code == 200) {
                    def data = okResponse(response, parseBody(response))
                    require(data.total == 24, "calendar total ${data.total}")
                    require(data.last == true, 'calendar last')
                    require(data.page == 0, 'calendar page')
                    assertIds(data.items, acc.calendar_ids.collect { it as long } as List, 'task-calendar-stable')
                    def newEtag = response.headers.get('etag')
                    require(newEtag != null && newEtag.toString(), 'calendar etag missing')
                    def newHash = sha256(response.body)
                    if (savedEtag) {
                        require(newEtag.toString() != savedEtag.toString(), 'calendar etag not updated after 200')
                        require(savedHash == null || newHash != savedHash.toString(), 'calendar body unchanged after 200')
                    }
                    vars.put('calendarEtag', newEtag.toString())
                    vars.put('calendarBodyHash', newHash)
                    fields.mode = savedEtag ? 'changed' : 'initial'
                } else {
                    fail('http-' + response.code)
                }
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            if (unifiedOfficeGroup && !founderObserver
                    && (ctx.getCurrentSampler().getPropertyAsString('perfPhase') ?: '').trim() == 'formal') {
                int tick = ((vars.get('formalTick') ?: '0') as int) + 1
                vars.put('formalTick', tick.toString())
                vars.put('notifyDue', (tick % 4 == 0) ? 'true' : 'false')
                int jtick = (vars.get('mixedJournalTick') ?: '999999') as int
                boolean done = vars.get('mixedJournalDone') == 'true'
                vars.put('journalDue', (!done && tick == jtick) ? 'true' : 'false')
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-changed': {
            fields.mode = 'changed'
            def acc = account()
            def oldEtag = vars.get('calendarEtag')
            def taskId = acc.calendar_task_id as long
            def manifest = getManifest()
            def putResponse = request('PUT', "/api/tasks/${taskId}", null, [:],
                    [name: "changed-${uid}", detail: 'fixture',
                     startTime: manifest.start_iso, endTime: manifest.end_iso])
            try {
                def putData = okResponse(putResponse, parseBody(putResponse))
                require(putData.task?.status == 'PENDING_REVIEW', "status ${putData.task?.status}")
                response = request('GET', '/api/tasks', calendarParams(),
                        oldEtag ? ['If-None-Match': oldEtag.toString()] : [:], null)
                def data = okResponse(response, parseBody(response))
                require(response.code == 200, 'poll not 200')
                require(data.total == 23, "changed total ${data.total}")
                require(data.last == true, 'changed last')
                require(data.items?.size() == 23, 'changed items')
                require(!data.items.any { it.id == taskId }, 'edited task still in calendar')
                def newEtag = response.headers.get('etag')
                require(newEtag != null && newEtag.toString(), 'new etag missing')
                require(newEtag != oldEtag, 'etag not updated')
                vars.put('calendarEtag', newEtag.toString())
            } catch (AssertionError ex) {
                if (response == null) response = putResponse
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-invalidated-recompute': {
            fields.mode = 'recomputed'
            def state = readState(stateFile())
            def oldEtag = state.task_etag
            response = request('GET', '/api/tasks', taskPageParams(0, 20),
                    oldEtag ? ['If-None-Match': oldEtag.toString()] : [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                def acc = account()
                require(response.code == 200, 'recomputed not 200')
                require(data.total == acc.default_ids.size(), 'recomputed total')
                require(data.items?.size() == 20, 'recomputed items')
                def newEtag = response.headers.get('etag')
                require(newEtag && newEtag != oldEtag, 'recomputed etag not changed')
                require(sha256(response.body) != state.task_body_hash, 'recomputed body unchanged')
                state.task_etag_new = newEtag
                writeState(stateFile(), state)
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-index-miss': {
            def mode = props.get('indexMode', 'prime')
            fields.mode = mode
            fields.page = 0
            def params = taskPageParams(0, 20)
            if (mode == 'prime') {
                try {
                    def login = loginRaw(uid)
                    response = request('GET', '/api/tasks', params, [:], null)
                    def data = okResponse(response, parseBody(response))
                    def acc = account()
                    require(data.total == acc.default_ids.size(), 'index-prime total')
                    require(data.items?.size() == 20, 'index-prime items')
                    def etag = response.headers.get('etag')
                    require(etag != null && etag.toString(), 'index-prime etag missing')
                    writeState(indexStateFile(), [uid: uid, token: login.token, etag: etag,
                                                 body_hash: sha256(response.body), total: data.total])
                } catch (AssertionError ex) {
                    error = classifyError(ex)
                }
            } else {
                def state = readState(indexStateFile())
                vars.put('token', state.token?.toString() ?: '')
                response = request('GET', '/api/tasks', params,
                        state.etag ? ['If-None-Match': state.etag.toString()] : [:], null)
                try {
                    if (response.code != 304) fail('http-' + response.code)
                    require((response.headers.get('etag') ?: '') == state.etag?.toString(), 'index etag changed')
                    require(!response.body, 'index 304 body not empty')
                } catch (AssertionError ex) {
                    error = classifyError(ex)
                }
            }
            finish(label, response, error, fields)
            return
        }
        case 'journal-create': {
            fields.query = 'journal-create'
            def manifest = getManifest()
            def content = "create-${uid}"
            response = request('PUT', '/api/journals/daily', null, [:],
                    [creatorId: uid, date: manifest.day, content: content])
            try {
                def data = okResponse(response, parseBody(response))
                require(data.saved == true, 'journal saved flag')
                def journal = data.journal
                require(journal?.id != null && journal.id > 0, 'journal id missing')
                require(journal.creatorId == uid, 'journal creator mismatch')
                require(journal.date == manifest.day, "journal date ${journal.date}")
                require(journal.content == content, 'journal content mismatch')
                if (props.get('save_journal_state', 'false') == 'true') {
                    def state = readState(stateFile())
                    state.journal_id = journal.id
                    state.journal_content = content
                    writeState(stateFile(), state)
                }
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            if (unifiedOfficeGroup && !founderObserver) {
                vars.put('mixedJournalDone', 'true')
                vars.put('journalDue', 'false')
            }
            finish(label, response, error, fields)
            return
        }
        case 'journal-update': {
            fields.query = 'journal-update'
            def manifest = getManifest()
            def state = readState(stateFile())
            def content = "update-${uid}"
            require(state.journal_id != null, 'missing journal id')
            response = request('PUT', "/api/journals/${state.journal_id}", null, [:], [content: content])
            try {
                def data = okResponse(response, parseBody(response))
                def journal = data.journal
                require(journal?.id == state.journal_id, 'journal update id mismatch')
                require(journal?.content == content, 'journal update content mismatch')
                require(journal?.date == manifest.day, 'journal update date mismatch')
                state.journal_content = content
                writeState(stateFile(), state)
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'journal-readback': {
            fields.query = 'journal-readback'
            def manifest = getManifest()
            def state = readState(stateFile())
            response = request('GET', '/api/journals',
                    [creatorId: uid, start: manifest.day, end: manifest.day, page: 0, size: 20],
                    [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.total == 1, "journal readback total ${data.total}")
                require(data.items?.size() == 1, 'journal readback items')
                def item = data.items[0]
                require(item.id == state.journal_id, 'journal readback id mismatch')
                require(item.date == manifest.day, 'journal readback date mismatch')
                require(item.creatorId == uid, 'journal readback creator mismatch')
                require(item.content == state.journal_content, 'journal readback content mismatch')
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notifications-trigger': {
            fields.query = 'notifications-trigger'
            def manifest = getManifest()
            def acc = account()
            def lid = manifest.customers[uid.toString()]
            def tick = ((vars.get('triggerTick') ?: '0') as int) + 1
            vars.put('triggerTick', tick.toString())
            def content = "trigger-${uid}-${tick}-${System.currentTimeMillis()}"
            def at = Instant.now().truncatedTo(ChronoUnit.MILLIS).toString()
            response = request('POST', "/api/customers/${lid}/liaisons", null, [:],
                    [liaisonAt: at, content: content])
            try {
                def data = okResponse(response, parseBody(response))
                require(data.id != null && data.id > 0, 'liaison id missing')
                require(data.customerId == lid, 'liaison customer mismatch')
                require(data.authorUserId == uid, 'liaison author mismatch')
                require(data.status == 'PENDING', "liaison status ${data.status}")
                if (captureDir) {
                    synchronized (ctx.getThreadGroup()) {
                        def triggers = new File(captureDir, "triggers-${uid}.csv")
                        boolean fresh = !triggers.exists() || triggers.length() == 0
                        def w = new PrintWriter(new java.io.FileWriter(triggers, true), true)
                        if (fresh) w.println('utc_ms,liaison_id,customer_id,author_uid')
                        w.println("${System.currentTimeMillis()},${data.id},${lid},${uid}")
                        w.close()
                    }
                }
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notifications-list': {
            fields.query = 'notifications-list'
            def acc = account()
            response = request('GET', '/api/notifications',
                    [page: 0, size: 20, filter: 'ALL', category: 'ALL'], [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.page == 0 && data.size == 20, 'list page/size')
                require(data.items != null, 'list items missing')
                require(data.items.size() <= 20, 'list items oversized')
                int expected = (acc.history ?: 0) as int
                if (acc.role == 'employee' || acc.role == 'head') {
                    require(data.total == expected, "list total ${data.total} != ${expected}")
                    require(data.items.size() == Math.min(20, expected), 'list page length')
                    require(data.last == (20 >= expected), 'list last mismatch')
                } else if (acc.role == 'read-probe') {
                    require(data.total == expected, "probe list total ${data.total}")
                } else {
                    require(data.total >= 0, 'founder total negative')
                }
                data.items.each { item ->
                    require(item.id != null && item.title != null && item.occurredAt != null,
                            'list item shape')
                }
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notification-unread-count': {
            fields.query = 'notification-unread-count'
            def acc = account()
            response = request('GET', '/api/notifications/unread-count', null, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.unreadCount != null && data.unreadCount >= 0, 'unread count invalid')
                if (acc.role == 'employee' || acc.role == 'head') {
                    require(data.unreadCount == acc.unread, "unread ${data.unreadCount} != ${acc.unread}")
                }
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notifications-detail': {
            fields.query = 'notifications-detail'
            def acc = account()
            def tick = ((vars.get('detailTick') ?: '0') as int) + 1
            vars.put('detailTick', tick.toString())
            def ids = acc.notification_ids
            require(ids != null && !ids.isEmpty(), 'no notification ids for detail')
            def targetId = ids[(tick - 1) % ids.size()] as long
            fields.page = targetId
            response = request('GET', "/api/notifications/${targetId}", null, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.id == targetId, 'detail id mismatch')
                require(data.eventType != null && data.title != null, 'detail shape')
                if (tick == 1) {
                    fields.mode = 'detail-with-forbidden-probe'
                    def manifest = getManifest()
                    int userCount = (manifest.user_count ?: 50) as int
                    def other = (uid % userCount) + 1
                    if (other == uid) other = (other % userCount) + 1
                    def foreign = manifest.accounts[other.toString()].notification_ids[0] as long
                    def denied = request('GET', "/api/notifications/${foreign}", null, [:], null)
                    require(denied.code == 403 || denied.code == 404, "foreign read code ${denied.code}")
                    def deniedBody = parseBody(denied)
                    require(deniedBody?.success != true, 'foreign read succeeded')
                }
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notification-read': {
            fields.query = 'notification-read'
            fields.mode = 'probe'
            def acc = account()
            def tick = ((vars.get('readTick') ?: '0') as int) + 1
            vars.put('readTick', tick.toString())
            def ids = acc.unread_ids
            require(ids != null && tick <= ids.size(), 'read probe unread exhausted')
            def targetId = ids[tick - 1] as long
            fields.page = targetId
            def before = request('GET', '/api/notifications/unread-count', null, [:], null)
            def beforeData = okResponse(before, parseBody(before))
            def beforeCount = beforeData.unreadCount as long
            response = request('PUT', "/api/notifications/${targetId}/read", null, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.readAt != null, 'readAt missing')
                require((data.unreadCount as long) == beforeCount - 1L,
                        "unread did not decrease by one: ${beforeCount} -> ${data.unreadCount}")
                def check = request('GET', "/api/notifications/${targetId}", null, [:], null)
                def detail = okResponse(check, parseBody(check))
                require(detail.readAt != null, 'read state not persisted')
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notification-push-preflight': {
            fields.query = 'notification-push-preflight'
            fields.mode = 'preflight'
            def control = request('GET', '/__loadtest/push/preflight', null, [:], null)
            response = control
            try {
                def data = controlResponse(control)
                require(data.ok == true && data.uniquePrimaryRecorder == true, 'push preflight assembly')
                require(data.schedulerUsesRecorder == true, 'scheduler not using recorder')
                require(data.emasEnabled == false && data.emasAdapterPresent == false, 'emas adapter active')
                require(data.emasAppKeyEmpty == true, 'emas app key loaded')
                require(data.primaryPort?.toString()?.contains('LocalPushRecorder'), 'primary port mismatch')
                def reset = request('POST', '/__loadtest/push/reset', null, [:], [:])
                require(reset.code == 200, 'push reset failed')
                def manifest = getManifest()
                def cid = manifest.customers[uid.toString()]
                def sink = sinkFile()
                def beforeIds = new HashSet()
                if (sink.exists()) {
                    sink.eachLine('UTF-8') { line ->
                        if (line.trim()) {
                            try {
                                def obj = new JsonSlurper().parseText(line)
                                if (obj.kind == 'result') beforeIds.add(obj.notificationId as long)
                            } catch (Exception ignoredParse) {}
                        }
                    }
                }
                def at = Instant.now().truncatedTo(ChronoUnit.MILLIS).toString()
                def trigger = request('POST', "/api/customers/${cid}/liaisons", null, [:],
                        [liaisonAt: at, content: "preflight-${uid}-${System.currentTimeMillis()}"])
                def trig = okResponse(trigger, parseBody(trigger))
                require(trig.id != null, 'preflight liaison missing')
                long matched = -1
                long deadline = System.currentTimeMillis() + 10000
                while (System.currentTimeMillis() < deadline && matched < 0) {
                    if (sink.exists()) {
                        sink.eachLine('UTF-8') { line ->
                            if (line.trim() && matched < 0) {
                                try {
                                    def obj = new JsonSlurper().parseText(line)
                                    if (obj.kind == 'result' && obj.recipientUserId == ((manifest.founder_id ?: 51) as long)
                                            && !beforeIds.contains(obj.notificationId as long) && obj.outcome == 'success') {
                                        matched = obj.notificationId as long
                                    }
                                } catch (Exception ignoredParse) {}
                            }
                        }
                    }
                    if (matched < 0) Thread.sleep(100)
                }
                require(matched > 0, 'calibration notification did not reach recorder')
                def info = [ok: true, primaryPort: data.primaryPort, schedulerUsesRecorder: data.schedulerUsesRecorder,
                            emasEnabled: data.emasEnabled, emasAdapterPresent: data.emasAdapterPresent,
                            liaisonId: trig.id, notificationId: matched, recipientUserId: manifest.founder_id ?: 51]
                new File(captureDir, 'preflight.json').setText(JsonOutput.prettyPrint(JsonOutput.toJson(info)), 'UTF-8')
            } catch (AssertionError ex) {
                error = classifyError(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notifications-push-calibration': {
            fields.query = 'notifications-push-calibration'
            fields.mode = 'calibration'
            def manifest = getManifest()
            def cid = manifest.customers[uid.toString()]
            def sink = sinkFile()
            def readLines = { ->
                def list = []
                if (sink.exists()) {
                    sink.eachLine('UTF-8') { line ->
                        if (line.trim()) {
                            try { list.add(new JsonSlurper().parseText(line)) } catch (Exception ignoredParse) {}
                        }
                    }
                }
                list
            }
            def reset = request('POST', '/__loadtest/push/reset', null, [:], [:])
            require(reset.code == 200, 'push reset failed')
            // Slow response latch: business response and commit must be visible while push is blocked.
            def setSlow = request('POST', '/__loadtest/push/mode', null, [:], [mode: 'slow'])
            require(setSlow.code == 200, 'set slow failed')
            def slowStart = System.currentTimeMillis()
            def slowTrigger = request('POST', "/api/customers/${cid}/liaisons", null, [:],
                    [liaisonAt: Instant.now().truncatedTo(ChronoUnit.MILLIS).toString(),
                     content: "calib-slow-${uid}-${slowStart}"])
            long slowElapsed = System.currentTimeMillis() - slowStart
            response = slowTrigger
            require(slowTrigger.code == 200, 'slow trigger status')
            def slowData = okResponse(slowTrigger, parseBody(slowTrigger))
            require(slowElapsed < 3000, "business response waited for slow push: ${slowElapsed}ms")
            Map stats = null
            long deadline = System.currentTimeMillis() + 10000
            while (System.currentTimeMillis() < deadline) {
                def r = request('GET', '/__loadtest/push/stats', null, [:], null)
                stats = controlResponse(r)
                if ((stats.blocked as int) >= 1 && (stats.slowReady as int) >= 1) break
                Thread.sleep(50)
            }
            require(stats != null && (stats.blocked as int) >= 1, 'slow push never blocked')
            require(stats.slowReady >= 1 && stats.lastCommitted == true, 'commit not verified at stub entry')
            def release = request('POST', '/__loadtest/push/release', null, [:], [:])
            require(release.code == 200, 'release failed')
            deadline = System.currentTimeMillis() + 10000
            long slowNotification = -1
            while (System.currentTimeMillis() < deadline && slowNotification < 0) {
                def lines = readLines()
                lines.each { obj ->
                    if (obj.kind == 'result' && obj.outcome == 'success' && obj.recipientUserId == ((manifest.founder_id ?: 51) as long)) {
                        def entries = lines.findAll { it.kind == 'entry' && it.notificationId == obj.notificationId
                                && it.committed == true }
                        if (!entries.isEmpty()) slowNotification = obj.notificationId as long
                    }
                }
                if (slowNotification < 0) Thread.sleep(100)
            }
            require(slowNotification > 0, 'slow release result missing')
            // First-failure mode: exactly two attempts for the same event/recipient, first fail then success.
            def beforeIds = readLines().findAll { it.kind == 'result' }.collect { it.notificationId as long } as Set
            def setFail = request('POST', '/__loadtest/push/mode', null, [:], [mode: 'first-failure'])
            require(setFail.code == 200, 'set first-failure failed')
            def ffStart = System.currentTimeMillis()
            def ffTrigger = request('POST', "/api/customers/${cid}/liaisons", null, [:],
                    [liaisonAt: Instant.now().truncatedTo(ChronoUnit.MILLIS).toString(),
                     content: "calib-ff-${uid}-${ffStart}"])
            require(ffTrigger.code == 200, 'first-failure trigger status')
            def ffData = okResponse(ffTrigger, parseBody(ffTrigger))
            long ffNotification = -1
            deadline = System.currentTimeMillis() + 15000
            while (System.currentTimeMillis() < deadline && ffNotification < 0) {
                def lines = readLines().findAll { it.kind == 'result' && !beforeIds.contains(it.notificationId as long)
                        && it.recipientUserId == ((manifest.founder_id ?: 51) as long) }
                if (lines.size() >= 2) ffNotification = lines[0].notificationId as long
                if (ffNotification < 0) Thread.sleep(100)
            }
            require(ffNotification > 0, 'first-failure attempts missing')
            Thread.sleep(1500)
            def ffResults = readLines().findAll { it.kind == 'result' && it.notificationId == ffNotification }
            require(ffResults.size() == 2, "expected exactly 2 attempts, got ${ffResults.size()}")
            require(ffResults[0].attempt == 1 && ffResults[0].outcome == 'fail', 'first attempt mismatch')
            require(ffResults[1].attempt == 2 && ffResults[1].outcome == 'success', 'second attempt mismatch')
            require(ffResults[0].token == ffResults[1].token, 'idempotent token changed')
            def setSuccess = request('POST', '/__loadtest/push/mode', null, [:], [mode: 'success'])
            require(setSuccess.code == 200, 'restore success mode failed')
            def info = [ok: true, slow: [liaisonId: slowData.id, notificationId: slowNotification,
                                            businessElapsedMs: slowElapsed, blocked: stats.blocked,
                                            committed: stats.lastCommitted],
                        firstFailure: [liaisonId: ffData.id, notificationId: ffNotification,
                                       attempts: ffResults.collect { [attempt: it.attempt, outcome: it.outcome] }]]
            new File(captureDir, 'push-calibration.json').setText(JsonOutput.prettyPrint(JsonOutput.toJson(info)), 'UTF-8')
            finish(label, ffTrigger, error, fields)
            return
        }
        default:
            error = 'assertion'
            finish(label, response, error, fields)
    }
} catch (Throwable ex) {
    def code = ex.getClass().getSimpleName()
    def error = code.contains('Timeout') ? 'timeout' : (ex instanceof AssertionError ? 'assertion' : 'transport')
    finish(label, null, error, [mode: 'ordinary'])
}
