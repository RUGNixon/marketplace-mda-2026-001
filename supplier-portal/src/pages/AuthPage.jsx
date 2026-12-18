import { useState } from 'react'
import { Navigate } from 'react-router-dom'
import { Eye, EyeOff, Store } from 'lucide-react'
import { useAuth } from '../context/useAuth'
import { formatError } from '../utils/format'

export function AuthPage() {
  const {
    user,
    supplierProfile,
    needsOnboarding,
    loading,
    authError,
    signIn,
    registerSupplier,
    completeOnboarding,
    signOut,
    clearAuthError,
  } = useAuth()

  const [mode, setMode] = useState('login') // 'login' | 'register'
  const [showPassword, setShowPassword] = useState(false)
  const [submitting, setSubmitting] = useState(false)
  const [infoMsg, setInfoMsg] = useState('')
  const [localError, setLocalError] = useState('')

  const [loginForm, setLoginForm] = useState({ email: '', password: '' })
  const [regForm, setRegForm] = useState({
    fullName: '',
    email: '',
    password: '',
    businessName: '',
    businessPhone: '',
    businessEmail: '',
    businessAddress: '',
    businessDescription: '',
  })
  const [onboardForm, setOnboardForm] = useState({
    businessName: '',
    businessPhone: '',
    businessEmail: '',
    businessAddress: '',
    businessDescription: '',
  })

  if (!loading && user && supplierProfile) {
    return <Navigate to="/" replace />
  }

  const handleLogin = async (e) => {
    e.preventDefault()
    if (submitting) return
    setSubmitting(true)
    setLocalError('')
    setInfoMsg('')
    await signIn(loginForm.email, loginForm.password)
    setSubmitting(false)
  }

  const handleRegister = async (e) => {
    e.preventDefault()
    if (submitting) return
    setSubmitting(true)
    setLocalError('')
    setInfoMsg('')
    try {
      const res = await registerSupplier(regForm)
      if (res.ok && res.needsEmailVerification) {
        setInfoMsg(
          'Account created! Please check your email inbox to confirm your address, then sign in here to complete your supplier store setup.'
        )
        setMode('login')
      }
    } catch (err) {
      setLocalError(formatError(err))
    } finally {
      setSubmitting(false)
    }
  }

  const handleOnboarding = async (e) => {
    e.preventDefault()
    if (submitting) return
    setSubmitting(true)
    setLocalError('')
    try {
      await completeOnboarding({
        ...onboardForm,
        businessEmail: onboardForm.businessEmail || user?.email,
      })
    } catch (err) {
      setLocalError(formatError(err))
    } finally {
      setSubmitting(false)
    }
  }

  const displayError = localError || authError

  if (!loading && needsOnboarding) {
    return (
      <div className="auth-page">
        <div className="auth-card">
          <div className="auth-header">
            <div className="sidebar-brand-mark">
              <Store size={22} aria-hidden="true" />
            </div>
            <div>
              <h1>Complete Supplier Profile</h1>
              <p>Signed in as {user?.email}. Register your business store to continue.</p>
            </div>
          </div>

          {displayError ? (
            <div className="alert alert-error" role="status" aria-live="polite" style={{ marginBottom: '1rem' }}>
              <span>{displayError}</span>
            </div>
          ) : null}

          <form onSubmit={handleOnboarding}>
            <div className="form-field">
              <label htmlFor="ob-business-name">
                Business name <span aria-hidden="true">*</span>
              </label>
              <input
                id="ob-business-name"
                name="business_name"
                type="text"
                className="input"
                required
                value={onboardForm.businessName}
                onChange={(e) => setOnboardForm((p) => ({ ...p, businessName: e.target.value }))}
              />
            </div>

            <div className="form-field">
              <label htmlFor="ob-phone">Business phone</label>
              <input
                id="ob-phone"
                name="business_phone"
                type="tel"
                className="input"
                autoComplete="tel"
                value={onboardForm.businessPhone}
                onChange={(e) => setOnboardForm((p) => ({ ...p, businessPhone: e.target.value }))}
              />
            </div>

            <div className="form-field">
              <label htmlFor="ob-address">Business address</label>
              <input
                id="ob-address"
                name="business_address"
                type="text"
                className="input"
                autoComplete="street-address"
                value={onboardForm.businessAddress}
                onChange={(e) => setOnboardForm((p) => ({ ...p, businessAddress: e.target.value }))}
              />
            </div>

            <div className="form-field">
              <label htmlFor="ob-desc">Business description</label>
              <textarea
                id="ob-desc"
                name="business_description"
                className="textarea"
                value={onboardForm.businessDescription}
                onChange={(e) => setOnboardForm((p) => ({ ...p, businessDescription: e.target.value }))}
              />
            </div>

            <div className="actions-row" style={{ justifyContent: 'space-between' }}>
              <button type="button" className="btn btn-secondary" onClick={signOut}>
                Sign out
              </button>
              <button type="submit" className="btn btn-primary" disabled={submitting}>
                {submitting ? 'Submitting application...' : 'Submit Supplier Application'}
              </button>
            </div>
          </form>
        </div>
      </div>
    )
  }

  return (
    <div className="auth-page">
      <div className="auth-card">
        <div className="auth-header">
          <div className="sidebar-brand-mark">
            <Store size={22} aria-hidden="true" />
          </div>
          <div>
            <h1>Supplier Management Portal</h1>
            <p>Manage your store, products, inventory, and orders</p>
          </div>
        </div>

        <div className="tab-strip" role="tablist" aria-label="Authentication mode" style={{ marginBottom: '1.25rem' }}>
          <button
            type="button"
            role="tab"
            aria-selected={mode === 'login'}
            className={`tab-btn ${mode === 'login' ? 'active' : ''}`}
            style={{ flex: 1 }}
            onClick={() => {
              setMode('login')
              setLocalError('')
              clearAuthError()
            }}
          >
            Sign In
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={mode === 'register'}
            className={`tab-btn ${mode === 'register' ? 'active' : ''}`}
            style={{ flex: 1 }}
            onClick={() => {
              setMode('register')
              setLocalError('')
              setInfoMsg('')
              clearAuthError()
            }}
          >
            Register as Supplier
          </button>
        </div>

        {infoMsg ? (
          <div className="alert alert-info" role="status" aria-live="polite" style={{ marginBottom: '1rem' }}>
            <span>{infoMsg}</span>
          </div>
        ) : null}

        {displayError ? (
          <div className="alert alert-error" role="status" aria-live="polite" style={{ marginBottom: '1rem' }}>
            <span>{displayError}</span>
          </div>
        ) : null}

        {mode === 'login' ? (
          <form onSubmit={handleLogin} method="post">
            <div className="form-field">
              <label htmlFor="sup-login-email">
                Email address <span aria-hidden="true">*</span>
              </label>
              <input
                id="sup-login-email"
                name="email"
                type="email"
                className="input"
                autoComplete="email"
                autoCorrect="off"
                autoCapitalize="none"
                spellCheck={false}
                enterKeyHint="next"
                required
                value={loginForm.email}
                onChange={(e) => {
                  setLoginForm((p) => ({ ...p, email: e.target.value }))
                  if (authError) clearAuthError()
                }}
              />
            </div>

            <div className="form-field">
              <label htmlFor="sup-login-password">
                Password <span aria-hidden="true">*</span>
              </label>
              <div className="password-wrap">
                <input
                  id="sup-login-password"
                  name="password"
                  type={showPassword ? 'text' : 'password'}
                  className="input"
                  autoComplete="current-password"
                  enterKeyHint="done"
                  required
                  value={loginForm.password}
                  onChange={(e) => setLoginForm((p) => ({ ...p, password: e.target.value }))}
                />
                <button
                  type="button"
                  className="password-toggle"
                  aria-pressed={showPassword}
                  aria-label={showPassword ? 'Hide password' : 'Show password'}
                  onClick={() => setShowPassword((prev) => !prev)}
                >
                  {showPassword ? <EyeOff size={18} aria-hidden="true" /> : <Eye size={18} aria-hidden="true" />}
                </button>
              </div>
            </div>

            <button
              type="submit"
              className="btn btn-primary"
              style={{ width: '100%', minHeight: '46px' }}
              disabled={submitting || loading}
            >
              {submitting ? 'Signing in...' : 'Sign in to Supplier Portal'}
            </button>
          </form>
        ) : (
          <form onSubmit={handleRegister} method="post">
            <div className="form-field">
              <label htmlFor="sup-reg-name">
                Your full name <span aria-hidden="true">*</span>
              </label>
              <input
                id="sup-reg-name"
                name="full_name"
                type="text"
                className="input"
                autoComplete="name"
                required
                value={regForm.fullName}
                onChange={(e) => setRegForm((p) => ({ ...p, fullName: e.target.value }))}
              />
            </div>

            <div className="form-field">
              <label htmlFor="sup-reg-email">
                Account email <span aria-hidden="true">*</span>
              </label>
              <input
                id="sup-reg-email"
                name="email"
                type="email"
                className="input"
                autoComplete="email"
                autoCorrect="off"
                autoCapitalize="none"
                spellCheck={false}
                required
                value={regForm.email}
                onChange={(e) => setRegForm((p) => ({ ...p, email: e.target.value }))}
              />
            </div>

            <div className="form-field">
              <label htmlFor="sup-reg-password">
                Password <span aria-hidden="true">*</span>
              </label>
              <div className="password-wrap">
                <input
                  id="sup-reg-password"
                  name="password"
                  type={showPassword ? 'text' : 'password'}
                  className="input"
                  autoComplete="new-password"
                  minLength={6}
                  required
                  value={regForm.password}
                  onChange={(e) => setRegForm((p) => ({ ...p, password: e.target.value }))}
                />
                <button
                  type="button"
                  className="password-toggle"
                  aria-pressed={showPassword}
                  aria-label={showPassword ? 'Hide password' : 'Show password'}
                  onClick={() => setShowPassword((prev) => !prev)}
                >
                  {showPassword ? <EyeOff size={18} aria-hidden="true" /> : <Eye size={18} aria-hidden="true" />}
                </button>
              </div>
              <span className="form-hint">Minimum 6 characters.</span>
            </div>

            <div className="form-field">
              <label htmlFor="sup-reg-business">
                Business / Store name <span aria-hidden="true">*</span>
              </label>
              <input
                id="sup-reg-business"
                name="business_name"
                type="text"
                className="input"
                required
                value={regForm.businessName}
                onChange={(e) => setRegForm((p) => ({ ...p, businessName: e.target.value }))}
              />
            </div>

            <div className="detail-grid" style={{ marginBottom: '0.5rem' }}>
              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="sup-reg-phone">Business phone</label>
                <input
                  id="sup-reg-phone"
                  name="business_phone"
                  type="tel"
                  className="input"
                  autoComplete="tel"
                  value={regForm.businessPhone}
                  onChange={(e) => setRegForm((p) => ({ ...p, businessPhone: e.target.value }))}
                />
              </div>

              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="sup-reg-address">Business address</label>
                <input
                  id="sup-reg-address"
                  name="business_address"
                  type="text"
                  className="input"
                  autoComplete="street-address"
                  value={regForm.businessAddress}
                  onChange={(e) => setRegForm((p) => ({ ...p, businessAddress: e.target.value }))}
                />
              </div>
            </div>

            <div className="form-field">
              <label htmlFor="sup-reg-desc">Business description</label>
              <textarea
                id="sup-reg-desc"
                name="business_description"
                className="textarea"
                value={regForm.businessDescription}
                onChange={(e) => setRegForm((p) => ({ ...p, businessDescription: e.target.value }))}
              />
            </div>

            <button
              type="submit"
              className="btn btn-primary"
              style={{ width: '100%', minHeight: '46px' }}
              disabled={submitting || loading}
            >
              {submitting ? 'Creating supplier account...' : 'Create Supplier Account'}
            </button>
          </form>
        )}
      </div>
    </div>
  )
}

