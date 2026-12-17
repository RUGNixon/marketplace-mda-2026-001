import { useCallback, useEffect, useState } from 'react'
import { supabase } from '../lib/supabase'
import { formatError } from '../utils/format'
import { AuthContext } from './useAuth'

async function fetchAdminRecord(authUser) {
  if (!authUser?.id) return null

  const { data, error } = await supabase
    .from('users')
    .select('id, auth_user_id, full_name, email, phone_number, role, is_active')
    .or(`auth_user_id.eq.${authUser.id},id.eq.${authUser.id}`)
    .maybeSingle()

  if (error) throw error
  return data
}

export function AuthProvider({ children }) {
  const [adminUser, setAdminUser] = useState(null)
  const [loading, setLoading] = useState(true)
  const [authError, setAuthError] = useState('')

  const resolveSession = useCallback(async (session) => {
    if (!session?.user) {
      setAdminUser(null)
      setLoading(false)
      return
    }

    try {
      const profile = await fetchAdminRecord(session.user)
      if (!profile) {
        await supabase.auth.signOut()
        setAdminUser(null)
        setAuthError(
          'No marketplace user profile is linked to this account. Ensure your public.users admin record exists.'
        )
      } else if (profile.role !== 'admin') {
        await supabase.auth.signOut()
        setAdminUser(null)
        setAuthError(
          `Access denied: role "${profile.role}" cannot access the Central Administrator Dashboard.`
        )
      } else if (!profile.is_active) {
        await supabase.auth.signOut()
        setAdminUser(null)
        setAuthError('Access denied: this administrator account has been deactivated.')
      } else {
        setAuthError('')
        setAdminUser(profile)
      }
    } catch (err) {
      setAdminUser(null)
      setAuthError(formatError(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    let active = true

    supabase.auth.getSession().then(({ data, error }) => {
      if (!active) return
      if (error) {
        setAuthError(formatError(error))
        setLoading(false)
        return
      }
      resolveSession(data.session)
    })

    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange((_event, session) => {
      if (!active) return
      resolveSession(session)
    })

    return () => {
      active = false
      subscription.unsubscribe()
    }
  }, [resolveSession])

  const signIn = useCallback(async (email, password) => {
    setAuthError('')
    const { data, error } = await supabase.auth.signInWithPassword({
      email: email.trim(),
      password,
    })

    if (error) {
      setAuthError(formatError(error))
      return { ok: false, error: formatError(error) }
    }

    const profile = await fetchAdminRecord(data.user)
    if (!profile || profile.role !== 'admin' || !profile.is_active) {
      await supabase.auth.signOut()
      const msg = !profile
        ? 'No marketplace user profile found for this account.'
        : profile.role !== 'admin'
          ? `Access denied: role "${profile.role}" does not have administrator privileges.`
          : 'Access denied: this administrator account is inactive.'
      setAuthError(msg)
      return { ok: false, error: msg }
    }

    setAdminUser(profile)
    return { ok: true }
  }, [])

  const signOut = useCallback(async () => {
    await supabase.auth.signOut()
    setAdminUser(null)
    setAuthError('')
  }, [])

  const clearAuthError = useCallback(() => setAuthError(''), [])

  return (
    <AuthContext.Provider
      value={{
        adminUser,
        loading,
        authError,
        signIn,
        signOut,
        clearAuthError,
      }}
    >
      {children}
    </AuthContext.Provider>
  )
}
