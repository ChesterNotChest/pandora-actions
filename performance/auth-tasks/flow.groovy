import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import java.net.URLEncoder
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.net.http.HttpTimeoutException
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.time.Duration

// Shared JSR223 sampler body for performance/auth-tasks.jmx. Each JMeter
// sampler is named after the test-plan check it records. All credentials come
// from the environment and are never written to captures or state files.

def label = ctx.getCurrentSampler().getName()
def baseUrl = props.get('baseUrl', 'http://127.0.0.1:18080')
def window = props.get('window', label)
def captureDir = props.get('captureDir')
def stateDir = props.get('stateDir')
def manifestFile = props.get('manifestFile')
def samplerEl = ctx.getCurrentSampler()
def perfUid = samplerEl.getPropertyAsString('perfUid')?.trim()
def uid = perfUid ? perfUid.toInteger() : (props.get('uid') ? props.get('uid').toInteger() : (ctx.getThreadNum() + 1))
def password = System.getenv('PERF_PASSWORD') ?: props.get('perfPassword')
def reuseSession = (props.get('reuse_session', 'false') == 'true')

def fail = { String message -> throw new AssertionError(message) }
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
    def builder = HttpRequest.newBuilder(java.net.URI.create(url)).timeout(Duration.ofSeconds(30))
    headers.each { k, v -> if (v != null) builder.header(k.toString(), v.toString()) }
    def token = vars.get('token')
    if (!token) {
        try { token = readState(stateFile()).get('token') } catch (Exception ignoredToken) {}
    }
    if (token && !headers.containsKey('Authorization')) builder.header('Authorization', 'Bearer ' + token)
    if (body != null) {
        builder.header('Content-Type', 'application/json')
        builder.method(method, HttpRequest.BodyPublishers.ofString(JsonOutput.toJson(body), StandardCharsets.UTF_8))
    } else {
        builder.method(method, HttpRequest.BodyPublishers.noBody())
    }
    def client = getClient()
    long start = System.nanoTime()
    long startMs = System.currentTimeMillis()
    HttpResponse<String> response
    try {
        response = client.send(builder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8))
    } catch (HttpTimeoutException ex) {
        return [code: 0, body: '', headers: [:], elapsed: (System.nanoTime() - start) / 1_000_000,
                startMs: startMs, timeout: true]
    } catch (Exception ex) {
        return [code: 0, body: '', headers: [:], elapsed: (System.nanoTime() - start) / 1_000_000,
                startMs: startMs, failure: ex.toString()]
    }
    def h = [:]
    response.headers().map().each { k, v -> h[k.toLowerCase()] = v.isEmpty() ? null : v[0] }
    [code: response.statusCode(), body: response.body(), headers: h,
     elapsed: (System.nanoTime() - start) / 1_000_000, startMs: startMs]
}

def parseBody = { response ->
    if (response.code == 304) return null
    try {
        return new JsonSlurper().parseText(response.body)
    } catch (Exception ex) {
        return null
    }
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
    try {
        def data = okResponse(response, parseBody(response))
        require(data.token != null && data.token.toString(), 'login token missing')
        vars.put('token', data.token.toString())
        [token: data.token.toString(), response: response]
    } catch (AssertionError ex) {
        [token: null, response: response, error: ex.message ?: 'assertion']
    }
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
    def path = new File(captureDir, "samples-${uid}.csv")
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
        // Reuse/index setup that issued no HTTP request must not look like traffic.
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
    def responseData = error ? error : 'OK'
    if (error && response?.body) responseData = responseData + '\n' + response.body
    SampleResult.setResponseData(responseData, 'UTF-8')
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
                    response = login.response
                    if (login.error) {
                        error = login.error.startsWith('http-') || login.error.startsWith('business-')
                                ? login.error : 'assertion'
                    } else {
                        writeState(stateFile(), [token: login.token])
                    }
                } catch (AssertionError ex) {
                    error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-')
                            ? ex.message : 'assertion'
                } catch (Exception ex) {
                    error = 'transport'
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
                if (login.error) fail(login.error)
            } catch (AssertionError ex) {
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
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
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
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
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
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
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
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
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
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
                def state = readState(stateFile())
                state.calendar_etag = etag
                state.calendar_body_hash = sha256(response.body)
                writeState(stateFile(), state)
            } catch (AssertionError ex) {
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-stable': {
            fields.mode = 'stable'
            def state = readState(stateFile())
            def etag = state.calendar_etag
            response = request('GET', '/api/tasks', calendarParams(),
                    etag ? ['If-None-Match': etag.toString()] : [:], null)
            try {
                if (response.code != 304) fail('http-' + response.code)
                require(etag != null, 'missing saved calendar etag')
                require((response.headers.get('etag') ?: '') == etag.toString(), 'calendar etag changed')
                require(!response.body, '304 calendar body not empty')
            } catch (AssertionError ex) {
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-changed': {
            fields.mode = 'changed'
            def acc = account()
            def state = readState(stateFile())
            def oldEtag = state.calendar_etag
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
                state.calendar_etag_new = newEtag
                writeState(stateFile(), state)
            } catch (AssertionError ex) {
                if (response == null) response = putResponse
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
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
                error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-index-miss': {
            def mode = ctx.getCurrentSampler().getPropertyAsString('perfMode')?.trim() ?:
                    props.get('indexMode', 'prime')
            fields.mode = mode
            fields.page = 0
            def params = taskPageParams(0, 20)
            def sqlWindow = (props.get('guiRunDir') && (mode in ['prime', 'replay', 'control']))
                    ? "index-${mode}".toString() : null
            def taskFetch = { String edge, String windowName ->
                def pythonExec = props.get('pythonExec')
                if (!pythonExec) {
                    def candidates = System.getProperty('os.name').toLowerCase().contains('win') ?
                            ['python', 'py', 'python3'] : ['python3', 'python']
                    pythonExec = candidates.find { candidate ->
                        try {
                            def probe = new ProcessBuilder(candidate, '--version')
                                    .redirectErrorStream(true).start()
                            probe.inputStream.getText('UTF-8')
                            return probe.waitFor() == 0
                        } catch (Throwable ignored) { return false }
                    } ?: candidates[0]
                    props.put('pythonExec', pythonExec)
                }
                def repo = props.get('guiRepo', System.getProperty('user.dir'))
                def pb = new ProcessBuilder(pythonExec.toString(), 'performance/gui/env_control.py',
                        'task-fetch', '--run', props.get('guiRunDir').toString(),
                        '--domain', 'index', '--tier', '1', '--window', windowName,
                        '--edge', edge)
                pb.directory(new File(repo.toString()))
                pb.redirectErrorStream(true)
                def proc = pb.start()
                def text = proc.inputStream.getText('UTF-8')
                int code = proc.waitFor()
                if (code != 0) fail('index-sql-helper:' + safeError(text))
                def lines = text.readLines().findAll { it.trim() }
                if (!lines) fail('index-sql-helper-empty')
                new JsonSlurper().parseText(lines[-1])
            }
            if (sqlWindow) {
                try {
                    taskFetch('start', sqlWindow)
                } catch (AssertionError ex) {
                    error = ex.message?.startsWith('index-sql-') ? ex.message : 'assertion'
                }
            }
            if (!error) {
                if (mode == 'prime') {
                    try {
                        def login = loginRaw(uid)
                        response = login.response
                        if (login.error) fail(login.error)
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
                        error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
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
                        error = ex.message?.startsWith('http-') || ex.message?.startsWith('business-') ? ex.message : 'assertion'
                    }
                }
            }
            if (sqlWindow) {
                try {
                    def result = taskFetch('end', sqlWindow)
                    long delta = result.task_fetch != null ? (result.task_fetch as long) : -1L
                    fields.task_fetch = delta
                    if (!error) {
                        if (mode == 'replay') require(delta > 0, "index-sql-replay-task-fetch:${delta}")
                        else if (mode == 'control') require(delta == 0, "index-sql-control-task-fetch:${delta}")
                        else if (mode == 'prime') require(delta > 0, "index-sql-prime-task-fetch:${delta}")
                    }
                } catch (AssertionError ex) {
                    if (!error) error = ex.message ?: 'assertion'
                }
            }
            finish(label, response, error, fields)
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
