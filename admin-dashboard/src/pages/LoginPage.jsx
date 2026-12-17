import { useState } from 'react'
import { Navigate } from 'react-router-dom'
import { Eye, EyeOff, ShieldCheck } from 'lucide-react'
import { useAuth } from '../context/useAuth'

export function LoginPage() {
  const { adminUser, loading, authError, signIn, clearAuthError } = useAuth()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [submitting, setSubmitting] = useState(false)

  if (!loading && adminUser) {
    return <Navigate to="/" replace />
  }

  const handleSubmit = async (e) => {
    e.preventDefault()
    if (submitting) return
    setSubmitting(true)
    await signIn(email, password)
    setSubmitting(false)
  }

  return (
    <div className="login-page">
      <div className="login-card">
        <div className="login-header">
          <div className="sidebar-brand-mark">
            <ShieldCheck size={22} aria-hidden="true" />
          </div>
          <div>
            <h1>Administrator Sign In</h1>
            <p>Central Marketplace Management Portal</p>
          </div>
        </div>

        {authError ? (
          <div className="alert alert-error" role="status" aria-live="polite" style={{ marginBottom: '1rem' }}>
            <span>{authError}</span>
          </div>
        ) : null}

        <form onSubmit={handleSubmit} method="post">
          <div className="form-field">
            <label htmlFor="admin-email">
              Email address <span aria-hidden="true">*</span>
            </label>
            <input
              id="admin-email"
              name="email"
              type="email"
              className="input"
              autoComplete="email"
              autoCorrect="off"
              autoCapitalize="none"
              spellCheck={false}
              enterKeyHint="next"
              required
              value={email}
              onChange={(e) => {
                setEmail(e.target.value)
                if (authError) clearAuthError()
              }}
              placeholder="admin@marketplace.rw"
            />
          </div>

          <div className="form-field">
            <label htmlFor="admin-password">
              Password <span aria-hidden="true">*</span>
            </label>
            <div className="password-wrap">
              <input
                id="admin-password"
                name="password"
                type={showPassword ? 'text' : 'password'}
                className="input"
                autoComplete="current-password"
                enterKeyHint="done"
                required
                value={password}
                onChange={(e) => {
                  setPassword(e.target.value)
                  if (authError) clearAuthError()
                }}
                placeholder="Enter your password"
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
            {submitting ? 'Verifying administrator access...' : 'Sign in to Dashboard'}
          </button>
        </form>
      </div>
    </div>
  )
}
