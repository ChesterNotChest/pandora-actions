package com.pandora.actions.push

/**
 * 原生注册/绑定/解绑的有效期与最新意图。
 *
 * Dart 侧超时只结束 MethodChannel 回复，不会取消 EMAS 的回调；退出、换号和新
 * 登录也会在旧回调返回前开始。这里用单调 generation 表示“最新一次意图”：
 *
 * - 旧 register 成功回调只有在 generation 与目标账号都仍是当前值时才能发起 bind；
 * - 旧 bind/unbind 成功后若 generation 已变化，调用方必须按当前 desired 状态再执行
 *   一次（bind 最新账号或 unbind），避免旧 A 的迟到 bind 覆盖 B；
 * - 超时把当前 generation 作废并把 desired 置空，迟到回调最多触发一次解绑，不会
 *   在 Dart 已收到 timeout 后重新绑定旧账号；
 * - 重放当前 desired 时沿用同一 generation，避免“修正操作”反过来又作废自己造成
 *   无限重试。
 *
 * 所有方法都在锁内读写，EMAS 回调线程与 MethodChannel 主线程可并发调用。
 */
internal class PushBindingGuard {

    data class Token(val generation: Long, val account: String?)

    enum class Reconcile { BIND, UNBIND }

    private var generation = 0L
    private var desiredAccount: String? = null
    private var registeredInProcess = false

    /** 当前进程收到 SDK register 成功回调后，可复用连接。 */
    @Synchronized
    fun isRegisteredInProcess(): Boolean = registeredInProcess

    /** 连接注册事实保留至进程结束，账号切换仍沿用 generation 校验。 */
    @Synchronized
    fun markRegisteredInProcess() {
        registeredInProcess = true
    }

    /** 新的注册意图：旧注册/绑定立即失效。 */
    @Synchronized
    fun beginRegister(account: String): Token {
        generation += 1
        desiredAccount = account
        return Token(generation, account)
    }

    /** 设备已注册时的直接绑定意图。 */
    @Synchronized
    fun beginBind(account: String): Token {
        generation += 1
        desiredAccount = account
        return Token(generation, account)
    }

    /** 退出/换号/撤销权限：旧注册、绑定、解绑都失效，最新意图是未绑定。 */
    @Synchronized
    fun beginUnbind(): Token {
        generation += 1
        desiredAccount = null
        return Token(generation, null)
    }

    /**
     * register 成功后的 bind 入口。
     *
     * 检查与读取在同一把锁内完成，避免“刚验证通过就切号”的窗口重新把旧
     * 账号写回 desired。这里沿用 register 的 generation：该 MethodChannel
     * 调用的 timeout 在 register→bind 之后仍能作废同一次 bind，不会被
     * “bind 换了一个新 token”绕过。
     */
    @Synchronized
    fun bindAfterRegister(register: Token): Token? {
        if (register.generation != generation || register.account != desiredAccount) {
            return null
        }
        return Token(generation, register.account)
    }

    @Synchronized
    fun isCurrent(token: Token): Boolean = token.generation == generation

    @Synchronized
    fun isCurrentRegister(token: Token): Boolean =
        token.generation == generation &&
            token.account != null &&
            token.account == desiredAccount

    /**
     * 当前那次 MethodChannel 调用已在原生侧超时：作废它并清空 desired。
     *
     * 之后到达的 register 成功不会再 bind；已经发出的 bind 若成功返回，会走
     * [reconcileAfterStaleSuccess] 得到 UNBIND，把迟到写入的旧账号清掉。
     */
    @Synchronized
    fun invalidate(token: Token) {
        if (token.generation != generation) return
        generation += 1
        desiredAccount = null
    }

    /**
     * 迟到操作成功返回后，返回需要重放的当前意图；失败不会改变远端状态，返回 null。
     */
    @Synchronized
    fun reconcileAfterStaleSuccess(token: Token): Reconcile? {
        if (token.generation == generation) return null
        return if (desiredAccount == null) Reconcile.UNBIND else Reconcile.BIND
    }

    /** 当前 desired 账号；沿用当前 generation，不反过来作废正在执行的修正。 */
    @Synchronized
    fun reassertDesired(): Token? {
        val account = desiredAccount ?: return null
        return Token(generation, account)
    }

    /** 当前 desired 是未绑定时，重放一次解绑；沿用当前 generation。 */
    @Synchronized
    fun reassertUnbind(): Token? {
        if (desiredAccount != null) return null
        return Token(generation, null)
    }
}
