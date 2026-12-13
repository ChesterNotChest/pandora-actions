package com.pandora.actions.push

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * PR #137 正式审查 P1 的原生状态机回归：
 * 超时/退出/换号后旧注册回调不得发起绑定，已经发出的旧 bind 迟到成功也必须
 * 按最新 desired 重放，最终不能停留在旧账号。
 */
class PushBindingGuardTest {

    @Test
    fun timeoutInvalidatesRegisterAndLateSuccessCannotBind() {
        val guard = PushBindingGuard()
        val register = guard.beginRegister("A")

        guard.invalidate(register)

        assertFalse(guard.isCurrent(register))
        assertNull("超时后旧 register 成功不得再发起 bind", guard.bindAfterRegister(register))
        assertEquals(
            PushBindingGuard.Reconcile.UNBIND,
            guard.reconcileAfterStaleSuccess(register),
        )
    }

    @Test
    fun registerTimeoutAlsoInvalidatesBindStartedFromSameCall() {
        val guard = PushBindingGuard()
        val register = guard.beginRegister("A")
        val bind = requireNotNull(guard.bindAfterRegister(register))

        assertEquals(
            "bind 必须沿用 register 的 generation，timeout 才能作废已发出的 bind",
            register.generation,
            bind.generation,
        )
        guard.invalidate(register)

        assertFalse(guard.isCurrent(bind))
        assertEquals(
            PushBindingGuard.Reconcile.UNBIND,
            guard.reconcileAfterStaleSuccess(bind),
        )
    }

    @Test
    fun switchingAccountMakesOldRegisterSuccessStale() {
        val guard = PushBindingGuard()
        val oldRegister = guard.beginRegister("A")
        guard.beginRegister("B")

        assertNull(guard.bindAfterRegister(oldRegister))
        assertFalse(guard.isCurrentRegister(oldRegister))
    }

    @Test
    fun lateBindSuccessAfterSwitchReassertsLatestAccount() {
        val guard = PushBindingGuard()
        val oldBind = requireNotNull(
            guard.bindAfterRegister(guard.beginRegister("A")),
        )

        val newBind = requireNotNull(
            guard.bindAfterRegister(guard.beginRegister("B")),
        )

        assertEquals(
            "旧 A 的 bind 晚完成后必须重放当前 B",
            PushBindingGuard.Reconcile.BIND,
            guard.reconcileAfterStaleSuccess(oldBind),
        )
        assertEquals("B", guard.reassertDesired()?.account)
        assertTrue("修正操作不得反过来作废当前 B 绑定", guard.isCurrent(newBind))
    }

    @Test
    fun lateBindSuccessAfterStopReassertsUnbind() {
        val guard = PushBindingGuard()
        val oldBind = requireNotNull(
            guard.bindAfterRegister(guard.beginRegister("A")),
        )

        guard.beginUnbind()

        assertEquals(
            "旧 A 的 bind 晚完成后必须解绑，不能复活旧账号",
            PushBindingGuard.Reconcile.UNBIND,
            guard.reconcileAfterStaleSuccess(oldBind),
        )
        val unbind = requireNotNull(guard.reassertUnbind())
        assertNull(unbind.account)
        assertTrue(guard.isCurrent(unbind))
    }

    @Test
    fun lateUnbindSuccessAfterNewLoginReassertsNewAccount() {
        val guard = PushBindingGuard()
        val oldUnbind = guard.beginUnbind()
        val newBind = requireNotNull(
            guard.bindAfterRegister(guard.beginRegister("B")),
        )

        assertEquals(
            "旧 unbind 晚完成后必须把当前 B 重新绑回来",
            PushBindingGuard.Reconcile.BIND,
            guard.reconcileAfterStaleSuccess(oldUnbind),
        )
        assertEquals("B", guard.reassertDesired()?.account)
        assertTrue(guard.isCurrent(newBind))
    }

    @Test
    fun timeoutOfIssuedBindMakesLateSuccessUnbind() {
        val guard = PushBindingGuard()
        val bind = guard.beginBind("A")

        guard.invalidate(bind)

        assertEquals(
            PushBindingGuard.Reconcile.UNBIND,
            guard.reconcileAfterStaleSuccess(bind),
        )
        assertNull(guard.reassertDesired())
    }

    @Test
    fun staleTimeoutCannotInvalidateNewerOperation() {
        val guard = PushBindingGuard()
        val oldBind = guard.beginBind("A")
        val newBind = requireNotNull(
            guard.bindAfterRegister(guard.beginRegister("B")),
        )

        guard.invalidate(oldBind)

        assertTrue(guard.isCurrent(newBind))
        assertEquals("B", guard.reassertDesired()?.account)
    }

    @Test
    fun reassertingDesiredDoesNotInvalidateItself() {
        val guard = PushBindingGuard()
        val bind = guard.beginBind("B")

        val first = requireNotNull(guard.reassertDesired())
        val second = requireNotNull(guard.reassertDesired())

        assertTrue(guard.isCurrent(bind))
        assertTrue(guard.isCurrent(first))
        assertTrue(guard.isCurrent(second))
        assertEquals(bind.generation, second.generation)
    }
}
