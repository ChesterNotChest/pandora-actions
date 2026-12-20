import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import java.net.HttpURLConnection
import java.net.Proxy
import java.net.SocketTimeoutException
import java.net.URL
import java.net.URLEncoder
import java.nio.charset.StandardCharsets

// Shared JMeter request driver for facility A/B office traffic. The business
// auth-tasks.jmx and office.jmx flows are intentionally not duplicated here.
// Sample rows keep utc_ms as request start time for runtime/mysql metrics;
// the JMeter JTL keeps the real per-request label/elapsed/success/thread.

def label = ctx.getCurrentSampler().getName()
def baseUrl = props.get('baseUrl', 'http://127.0.0.1:8080')
def window = props.get('window', label)
def captureDir = props.get('captureDir')
def stateDir = props.get('stateDir')
def manifestFile = props.get('manifestFile')
def groupName = (ctx.getThreadGroup()?.getName() ?: 'runtime').replaceAll('[^A-Za-z0-9_-]', '_')
def index = props.get('userIndex') ? props.get('userIndex').toInteger() : ctx.getThreadNum()
def uid = index + 1
def password = System.getenv('PERF_PASSWORD') ?: props.get('perfPassword')
def historySizes = [20, 100, 500]
def unreadSizes = [5, 20, 100]
def role = (index % 10 == 0) ? 'head' : 'employee'
def bucketIndex = index % 3
def history = historySizes[bucketIndex]
def unread = unreadSizes[bucketIndex]

def fail = { String message -> throw new AssertionError(message) }
def require = { boolean ok, String message -> if (!ok) fail(message) }
def classify = { Throwable ex ->
    def m = ex?.message
    (m?.startsWith('http-') || m?.startsWith('business-') ||
     m == 'transport' || m == 'timeout') ? m : 'assertion'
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

def stateLock = System.getProperties()
def stateFile = { -> new File(stateDir, "state-${uid}.json") }
def mutationMarkerFile = { -> new File(stateDir, 'mutation-done.json') }
def mutationTaskId = 61L
def readState = { ->
    def file = stateFile()
    if (!file.exists()) return [:]
    try {
        return new JsonSlurper().parse(file) as Map
    } catch (Exception ignored) {
        return [:]
    }
}
def writeStateFile = { File file, Map state ->
    file.parentFile.mkdirs()
    file.setText(JsonOutput.prettyPrint(JsonOutput.toJson(state)), 'UTF-8')
}
def updateState = { Map changes ->
    synchronized (stateLock) {
        def state = readState()
        state.putAll(changes)
        writeStateFile(stateFile(), state)
    }
}
def tokenValue = { -> (readState().token ?: '').toString() }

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
    long startMs = System.currentTimeMillis()
    long startNs = System.nanoTime()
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
        def token = tokenValue()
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
        conn.getHeaderFields().each { k, v ->
            if (k != null && v != null && !v.isEmpty()) h[k.toLowerCase()] = v[0]
        }
        long elapsed = (System.nanoTime() - startNs) / 1_000_000.0
        return [code: code, body: text, headers: h, elapsed: elapsed,
                startMs: startMs, finishMs: System.currentTimeMillis()]
    } catch (SocketTimeoutException ex) {
        long elapsed = (System.nanoTime() - startNs) / 1_000_000.0
        return [code: 0, body: '', headers: [:], elapsed: elapsed,
                startMs: startMs, finishMs: System.currentTimeMillis(), timeout: true]
    } catch (Exception ex) {
        long elapsed = (System.nanoTime() - startNs) / 1_000_000.0
        return [code: 0, body: '', headers: [:], elapsed: elapsed,
                startMs: startMs, finishMs: System.currentTimeMillis(),
                failure: ex.getClass().getSimpleName() + ':' + ex.getMessage()]
    } finally {
        if (conn != null) try { conn.disconnect() } catch (Exception ignoredClose) {}
    }
}

def parseBody = { response ->
    if (response == null || response.code == 304) return null
    try {
        return new JsonSlurper().parseText(response.body ?: '')
    } catch (Exception ex) {
        return null
    }
}

def okResponse = { response, Map data ->
    if (response?.timeout) fail('timeout')
    if (response?.failure) fail('transport')
    if (response?.code != 200) fail('http-' + (response?.code ?: 0))
    if (data == null) fail('assertion')
    if (data.success != true) fail('business-' + (data.error?.code ?: 'unknown'))
    data.data
}

def writeSample = { String sampleLabel, Map response, String error, Map fields ->
    if (!captureDir) return
    def path = new File(captureDir, "samples-${uid}-${groupName}.csv")
    def writer = vars.getObject('perfCsvWriter')
    if (writer == null) {
        path.parentFile.mkdirs()
        boolean fresh = !path.exists() || path.length() == 0
        writer = new PrintWriter(new java.io.FileWriter(path, true), true)
        if (fresh) writer.println('window,utc_ms,elapsed_ms,label,role,user,bucket,path,page,mode,status,error')
        vars.putObject('perfCsvWriter', writer)
    }
    def esc = { Object v ->
        def text = v == null ? '' : v.toString()
        text.contains(',') || text.contains('"') || text.contains('\n')
                ? '"' + text.replace('"', '""') + '"' : text
    }
    long startMs = response?.startMs ?: System.currentTimeMillis()
    double elapsed = response?.elapsed ?: 0.0
    writer.println([window, startMs, String.format(java.util.Locale.ROOT, '%.3f', elapsed),
                    sampleLabel, role, index, history, fields.path ?: '',
                    fields.page ?: '', fields.mode ?: 'ordinary',
                    response?.code ?: 0, error ?: ''].collect(esc).join(','))
}

def finish = { String sampleLabel, Map response, String error, Map fields ->
    if (response?.timeout) error = error ?: 'timeout'
    if (response?.failure) error = error ?: 'transport'
    boolean hasHttp = response != null && response.startMs != null
    long realStart = hasHttp ? (response.startMs as long) : System.currentTimeMillis()
    long elapsedMs = hasHttp ? Math.max(0L, Math.round((response.elapsed ?: 0) as double)) : 0L
    long idle = Math.max(0L, realStart - SampleResult.getStartTime())
    SampleResult.setIdleTime(idle)
    SampleResult.setTimeStamp(realStart)
    SampleResult.setEndTime(realStart + elapsedMs)
    SampleResult.setSampleLabel(sampleLabel)
    SampleResult.setResponseCode(response?.code ? response.code.toString() : '0')
    SampleResult.setResponseMessage(error ? error : 'OK')
    SampleResult.setResponseData(error ? error : 'OK', 'UTF-8')
    SampleResult.setSuccessful(!error)
    writeSample(sampleLabel, response, error, fields)
}

def calendarParams = { ->
    def m = getManifest()
    [['status', 'IN_PROGRESS'], ['status', 'TO_BE_CLOSED'], ['status', 'CLOSED'],
     ['associatedOnly', 'true'], ['page', '0'], ['size', '100'],
     ['rangeStart', m.month_start], ['rangeEnd', m.month_end]]
}
def inboxParams = { -> [['page', 0], ['size', 20], ['filter', 'ALL'], ['category', 'ALL']] }
def taskParams = { String name, int pageNo ->
    def params = [page: pageNo, size: 20]
    if (name == 'task-filter') params.put('keyword', 'PERFMATCH')
    if (name == 'task-filter') params.put('mineOnly', 'true')
    params
}
def expectedTotal = { String name -> name == 'task-filter' ? 30 : (role == 'head' ? 600 : 60) }

def checkTaskPage = { response, String name, int pageNo ->
    def data = okResponse(response, parseBody(response))
    int total = expectedTotal(name)
    require(data.total == total, "total ${data.total} != ${total}")
    require(data.page == pageNo, "page ${data.page} != ${pageNo}")
    require(data.items?.size() == 20, 'items size')
    require(data.last == (name == 'task-deep'), 'last mismatch')
    data
}

try {
    Map fields = [mode: 'ordinary']
    Map response = null
    String error = null
    switch (label) {
        case 'login': {
            fields.path = '/auth/login'
            fields.query = 'auth/login'
            try {
                require(password != null && !password.isEmpty(), 'PERF_PASSWORD missing')
                response = request('POST', '/api/auth/login', null, [:],
                        [username: "perf${uid}", password: password])
                def data = okResponse(response, parseBody(response))
                require(data.token != null && data.token.toString(), 'login token missing')
                updateState([token: data.token.toString()])
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'auth-me-probe': {
            fields.path = '/auth/me'
            fields.query = 'auth/me'
            response = request('GET', '/api/auth/me', null, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.user?.userId == uid, 'identity userId mismatch')
                require(data.user?.username == "perf${uid}", 'identity username mismatch')
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-full': {
            fields.path = '/tasks'
            fields.page = 0
            fields.mode = 'full'
            response = request('GET', '/api/tasks', calendarParams(), [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.total == 24, "calendar total ${data.total}")
                require(data.last == true, 'calendar last')
                require(data.page == 0, 'calendar page')
                def etag = response.headers.get('etag')
                require(etag != null && etag.toString(), 'calendar etag missing')
                updateState([task_etag: etag.toString()])
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notifications-full': {
            fields.path = '/notifications'
            fields.page = 0
            fields.mode = 'full'
            response = request('GET', '/api/notifications', inboxParams(), [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.total == history, "notification total ${data.total} != ${history}")
                require(data.items != null && data.items.size() <= 20, 'list items')
                def etag = response.headers.get('etag')
                require(etag != null && etag.toString(), 'notification etag missing')
                updateState([notif_etag: etag.toString()])
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'unread': {
            fields.path = '/notifications/unread-count'
            response = request('GET', '/api/notifications/unread-count', null, [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.unreadCount == unread, "unread ${data.unreadCount} != ${unread}")
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-default':
        case 'task-filter':
        case 'task-deep': {
            fields.path = '/tasks'
            int pageNo = label == 'task-deep' ? (role == 'head' ? 29 : 2) : 0
            fields.page = pageNo
            response = request('GET', '/api/tasks', taskParams(label, pageNo), [:], null)
            try {
                checkTaskPage(response, label, pageNo)
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-stable': {
            fields.path = '/tasks'
            fields.page = 0
            fields.mode = 'stable'
            def etag = readState().task_etag
            response = request('GET', '/api/tasks', calendarParams(),
                    etag ? ['If-None-Match': etag.toString()] : [:], null)
            try {
                require(etag != null, 'missing saved task etag')
                if (response.code == 304) {
                    require((response.headers.get('etag') ?: '') == etag.toString(), 'etag changed')
                    require(!response.body, '304 body not empty')
                } else {
                    fail('http-' + response.code)
                }
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notifications-stable': {
            fields.path = '/notifications'
            fields.page = 0
            def etag = readState().notif_etag
            response = request('GET', '/api/notifications', inboxParams(),
                    etag ? ['If-None-Match': etag.toString()] : [:], null)
            String sampleLabel = 'notifications-stable'
            try {
                require(etag != null, 'missing saved notification etag')
                if (response.code == 304) {
                    require((response.headers.get('etag') ?: '') == etag.toString(), 'etag changed')
                    require(!response.body, '304 body not empty')
                    fields.mode = 'stable'
                } else if (response.code == 200) {
                    def data = okResponse(response, parseBody(response))
                    require(data.total == history, "notification total ${data.total} != ${history}")
                    def newEtag = response.headers.get('etag')
                    require(newEtag != null && newEtag.toString(), 'notification etag missing')
                    updateState([notif_etag: newEtag.toString()])
                    fields.mode = 'recomputed'
                    sampleLabel = 'notifications-recomputed'
                } else {
                    fail('http-' + response.code)
                }
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(sampleLabel, response, error, fields)
            return
        }
        case 'task-browse': {
            fields.path = '/tasks'
            int tick = ((vars.get('browseTick') ?: '-1') as int) + 1
            vars.put('browseTick', tick.toString())
            int n = tick + index
            String name = (['task-default', 'task-filter', 'task-deep'])[n % 3]
            int pageNo = name == 'task-deep' ? (role == 'head' ? 29 : 2) : 0
            fields.page = pageNo
            response = request('GET', '/api/tasks', taskParams(name, pageNo), [:], null)
            try {
                checkTaskPage(response, name, pageNo)
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(name, response, error, fields)
            return
        }
        case 'journal-create': {
            fields.path = '/journals/daily'
            fields.query = 'journal-create'
            def manifest = getManifest()
            response = request('PUT', '/api/journals/daily', null, [:],
                    [creatorId: uid, date: manifest.day, content: 'runtime'])
            try {
                def data = okResponse(response, parseBody(response))
                require(data.saved == true, 'journal saved flag')
                require(data.journal?.content == 'runtime', 'journal content mismatch')
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'journal-probe': {
            fields.path = '/journals'
            fields.query = 'journal-probe'
            def manifest = getManifest()
            response = request('GET', '/api/journals',
                    [creatorId: uid, start: manifest.day, end: manifest.day], [:], null)
            try {
                def data = okResponse(response, parseBody(response))
                require(data.total == 1, "journal readback total ${data.total}")
                require(data.items?.size() == 1, 'journal readback items')
                require(data.items[0]?.content == 'runtime', 'journal readback content')
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'edit': {
            fields.path = "/tasks/${mutationTaskId}"
            if (index != 1) {
                def marker = mutationMarkerFile()
                long deadline = System.currentTimeMillis() + 15000L
                while (!marker.exists() && System.currentTimeMillis() < deadline) {
                    Thread.sleep(50L)
                }
                if (!marker.exists()) {
                    finish(label, null, 'assertion', fields)
                    return
                }
                SampleResult.setIgnore()
                return
            }
            def manifest = getManifest()
            response = request('PUT', "/api/tasks/${mutationTaskId}", null, [:],
                    [name: 'changed', detail: 'fixture',
                     startTime: manifest.start_iso, endTime: manifest.end_iso])
            try {
                def data = okResponse(response, parseBody(response))
                require(data.task?.status == 'PENDING_REVIEW', "status ${data.task?.status}")
                writeStateFile(mutationMarkerFile(),
                        [task_id: mutationTaskId, actor_uid: uid, at_ms: System.currentTimeMillis()])
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'task-calendar-changed': {
            fields.path = '/tasks'
            fields.page = 0
            fields.mode = 'changed'
            def etag = readState().task_etag
            response = request('GET', '/api/tasks', calendarParams(),
                    etag ? ['If-None-Match': etag.toString()] : [:], null)
            try {
                require(etag != null, 'missing saved task etag')
                if (index == 1) {
                    def data = okResponse(response, parseBody(response))
                    require(response.code == 200, 'changed task not 200')
                    require(data.total == 23, "changed total ${data.total}")
                    require(data.last == true, 'changed last')
                    require(data.items?.size() == 23, 'changed items')
                    require(!data.items.any { it.id == mutationTaskId }, 'edited task still in calendar')
                    def newEtag = response.headers.get('etag')
                    require(newEtag != null && newEtag.toString(), 'new etag missing')
                    require(newEtag != etag.toString(), 'etag not updated')
                    updateState([task_etag: newEtag.toString()])
                } else {
                    require(response.code == 304, 'unchanged task not 304')
                    require((response.headers.get('etag') ?: '') == etag.toString(), 'etag changed')
                    require(!response.body, '304 body not empty')
                }
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        case 'notifications-changed': {
            fields.path = '/notifications'
            fields.page = 0
            fields.mode = 'changed'
            def etag = readState().notif_etag
            response = request('GET', '/api/notifications', inboxParams(),
                    etag ? ['If-None-Match': etag.toString()] : [:], null)
            try {
                require(etag != null, 'missing saved notification etag')
                if (index == 0) {
                    def data = okResponse(response, parseBody(response))
                    require(response.code == 200, 'changed notification not 200')
                    require(data.total == history + 1, "changed total ${data.total}")
                    require(data.items && data.items[0].id > ((getManifest().last_notification_id ?: 0) as long),
                            'new notification id missing')
                    def newEtag = response.headers.get('etag')
                    require(newEtag != null && newEtag.toString(), 'new notification etag missing')
                    require(newEtag != etag.toString(), 'notification etag not updated')
                    updateState([notif_etag: newEtag.toString()])
                } else {
                    require(response.code == 304, 'unchanged notification not 304')
                    require((response.headers.get('etag') ?: '') == etag.toString(), 'notification etag changed')
                    require(!response.body, 'notification 304 body not empty')
                }
            } catch (AssertionError ex) {
                error = classify(ex)
            }
            finish(label, response, error, fields)
            return
        }
        default: {
            error = 'assertion'
            finish(label, response, error, fields)
        }
    }
} catch (Throwable ex) {
    def error = ex.getClass().getSimpleName().contains('Timeout') ? 'timeout' :
            (ex instanceof AssertionError ? classify(ex) : 'transport')
    finish(label, null, error, [mode: 'ordinary'])
}
