import { useCallback, useEffect, useState } from 'react'
import { formatError } from '../utils/format'

/**
 * Loads an async resource on mount/dependency change and provides a manual reload trigger.
 */
export function useAdminResource(fetcher, initialValue = null) {
  const [data, setData] = useState(initialValue)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [reloadTick, setReloadTick] = useState(0)

  const reload = useCallback(() => {
    setLoading(true)
    setError('')
    setReloadTick((t) => t + 1)
  }, [])

  useEffect(() => {
    let active = true

    Promise.resolve()
      .then(() => fetcher())
      .then((result) => {
        if (!active) return
        setData(result)
        setError('')
      })
      .catch((err) => {
        if (!active) return
        setError(formatError(err))
      })
      .finally(() => {
        if (!active) return
        setLoading(false)
      })

    return () => {
      active = false
    }
  }, [fetcher, reloadTick])

  return { data, loading, error, setError, reload }
}

