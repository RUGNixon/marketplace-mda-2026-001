import { useCallback, useEffect, useState } from 'react'
import { registerSupplierProfile } from '../api/supplierApi'
import { supabase } from '../lib/supabase'
import { formatError } from '../utils/format'
import { AuthContext } from './useAuth'

const ONBOARDING_STORAGE_KEY = 'pending_supplier_onboarding'

async function fetchAccountBundle(authUser) {
  if (!authUser?.id) return { user: null, supplierProfile: null }

  const { data: user, error: userError } = await supabase
    .from('users')
    .select('id, auth_user_id, full_name, email, phone_number, role, is_active')
    .or(`auth_user_id.eq.${authUser.id},id.eq.${authUser.id}`)
    .maybeSingle()

  if (userError) throw userError
  if (!user) return { user: null, supplierProfile: null }

  const { data: supplierProfile, error: supError } = await supabase
    .from('supplier_profiles')
    .select('*')
    .eq('user_id', user.id)
    .maybeSingle()

  if (supError) throw supError
  return { user, supplierProfile }
}

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null)
  const [supplierProfile, setSupplierProfile] = useState(null)
  const [loading, setLoading] = useState(true)
  const [authError, setAuthError] = useState('')

  const resolveSession = useCallback(async (session) => {
    if (!session?.user) {
      setUser(null)
      setSupplierProfile(null)
      setLoading(false)
      return
    }

    try {
      let bundle = await fetchAccountBundle(session.user)

      if (!bundle.user) {
        await supabase.auth.signOut()
        setUser(null)
        setSupplierProfile(null)
        setAuthError('User profile not found.')
        return
      }

      if (bundle.user.role === 'admin') {
        await supabase.auth.signOut()
        setUser(null)
        setSupplierProfile(null)
        setAuthError('Administrator accounts should sign in via the Central Administrator Dashboard.')
        return
      }

      if (!bundle.user.is_active) {
        await supabase.auth.signOut()
        setUser(null)
        setSupplierProfile(null)
        setAuthError('This account has been deactivated. Contact marketplace support.')
        return
      }

      // Complete pending onboarding if user just confirmed their email after registration
      if (!bundle.supplierProfile) {
        const rawPending = localStorage.getItem(ONBOARDING_STORAGE_KEY)
        if (rawPending) {
          try {
            const pending = JSON.parse(rawPending)
            if (pending?.businessName) {
              await registerSupplierProfile(pending)
              localStorage.removeItem(ONBOARDING_STORAGE_KEY)
              bundle = await fetchAccountBundle(session.user)
            }
          } catch {
            // Keep onboarding form available if auto-completion fails
          }
        }
      }

      setAuthError('')
      setUser(bundle.user)
      setSupplierProfile(bundle.supplierProfile)
    } catch (err) {
      setUser(null)
      setSupplierProfile(null)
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

  const signIn = useCallback(
    async (email, password) => {
      setAuthError('')
      const { data, error } = await supabase.auth.signInWithPassword({
        email: email.trim(),
        password,
      })

      if (error) {
        const msg = formatError(error)
        setAuthError(msg)
        return { ok: false, error: msg }
      }

      await resolveSession(data.session)
      return { ok: true }
    },
    [resolveSession]
  )

  const registerSupplier = useCallback(
    async ({
      fullName,
      email,
      password,
      businessName,
      businessPhone,
      businessEmail,
      businessAddress,
      businessDescription,
    }) => {
      setAuthError('')
      const onboardingPayload = {
        businessName,
        businessPhone: businessPhone || null,
        businessEmail: businessEmail || email.trim(),
        businessAddress: businessAddress || null,
        businessDescription: businessDescription || null,
      }

      const { data, error } = await supabase.auth.signUp({
        email: email.trim(),
        password,
        options: {
          data: {
            full_name: fullName.trim(),
          },
        },
      })

      if (error) {
        const msg = formatError(error)
        setAuthError(msg)
        return { ok: false, error: msg }
      }

      if (data.session) {
        await registerSupplierProfile(onboardingPayload)
        await resolveSession(data.session)
        return { ok: true, needsEmailVerification: false }
      }

      localStorage.setItem(ONBOARDING_STORAGE_KEY, JSON.stringify(onboardingPayload))
      return { ok: true, needsEmailVerification: true }
    },
    [resolveSession]
  )

  const completeOnboarding = useCallback(async (payload) => {
    const profile = await registerSupplierProfile(payload)
    localStorage.removeItem(ONBOARDING_STORAGE_KEY)
    const {
      data: { session },
    } = await supabase.auth.getSession()
    if (session) {
      const bundle = await fetchAccountBundle(session.user)
      setUser(bundle.user)
      setSupplierProfile(bundle.supplierProfile || profile)
    } else {
      setSupplierProfile(profile)
    }
    return profile
  }, [])

  const refreshAccount = useCallback(async () => {
    const {
      data: { session },
    } = await supabase.auth.getSession()
    if (session) {
      await resolveSession(session)
    }
  }, [resolveSession])

  const signOut = useCallback(async () => {
    localStorage.removeItem(ONBOARDING_STORAGE_KEY)
    await supabase.auth.signOut()
    setUser(null)
    setSupplierProfile(null)
    setAuthError('')
  }, [])

  const clearAuthError = useCallback(() => setAuthError(''), [])

  return (
    <AuthContext.Provider
      value={{
        user,
        supplierProfile,
        loading,
        authError,
        needsOnboarding: Boolean(user && !supplierProfile),
        signIn,
        registerSupplier,
        completeOnboarding,
        refreshAccount,
        signOut,
        clearAuthError,
        setUser,
        setSupplierProfile,
      }}
    >
      {children}
    </AuthContext.Provider>
  )
}

