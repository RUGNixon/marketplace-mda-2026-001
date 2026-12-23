import { useEffect, useId, useState } from 'react'
import { formatDateTime, formatError } from '../utils/format'

export function StarRatingMeter({ value = 0, count = 0, large = false, showEmptyText = true }) {
  const labelId = useId()
  const numericValue = Math.min(5, Math.max(0, Number(value) || 0))
  const totalCount = Math.max(0, Number(count) || 0)

  if (totalCount === 0 && showEmptyText) {
    return <span className="rating-inline-count">No ratings</span>
  }

  const formatted = numericValue.toFixed(1)

  return (
    <span className="rating-inline">
      <meter
        className={`rating ${large ? 'rating--lg' : ''}`}
        min={0}
        max={5}
        value={numericValue}
        style={{ '--control-value': numericValue }}
        aria-labelledby={labelId}
        aria-valuetext={`${formatted} out of 5 stars`}
      >
        {formatted} out of 5
      </meter>
      <span id={labelId}>
        <span className="visually-hidden">Average rating: </span>
        <span className="rating-inline-score">{formatted}</span>
        <span className="visually-hidden"> out of 5</span>
        {!large ? <span className="rating-inline-count"> ({totalCount})</span> : null}
      </span>
    </span>
  )
}

export function ProductRatingsPanel({ product, fetchRatings }) {
  const [reviews, setReviews] = useState([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')

  const total = Math.max(0, Number(product?.rating_count) || 0)
  const avg = Math.min(5, Math.max(0, Number(product?.rating_avg) || 0))

  const breakdown = [
    { stars: 5, count: Number(product?.rating_5_count) || 0 },
    { stars: 4, count: Number(product?.rating_4_count) || 0 },
    { stars: 3, count: Number(product?.rating_3_count) || 0 },
    { stars: 2, count: Number(product?.rating_2_count) || 0 },
    { stars: 1, count: Number(product?.rating_1_count) || 0 },
  ]

  useEffect(() => {
    let active = true
    if (!product?.id || !fetchRatings) return undefined

    setLoading(true)
    setError('')
    fetchRatings(product.id)
      .then((rows) => {
        if (active) setReviews(rows || [])
      })
      .catch((err) => {
        if (active) setError(formatError(err))
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => {
      active = false
    }
  }, [product?.id, fetchRatings])

  return (
    <section className="ratings-panel" aria-label="Customer ratings and verified reviews">
      <h3 style={{ margin: '0 0 0.75rem', fontSize: '0.98rem' }}>
        Customer Ratings & Verified Reviews
      </h3>

      <div className="ratings-summary-grid">
        <div>
          <div className="ratings-big-score">{total > 0 ? avg.toFixed(1) : '0.0'}</div>
          <div style={{ marginTop: '0.3rem' }}>
            <StarRatingMeter value={avg} count={total} large showEmptyText={false} />
          </div>
          <div className="cell-sub" style={{ marginTop: '0.35rem' }}>
            {total === 0
              ? 'No customer votes yet'
              : `Based on ${total} verified ${total === 1 ? 'purchase' : 'purchases'}`}
          </div>
        </div>

        <table className="rating-breakdown-table">
          <caption className="visually-hidden">Star rating distribution by star level</caption>
          <tbody>
            {breakdown.map((row) => {
              const pct = total > 0 ? Math.round((row.count / total) * 100) : 0
              return (
                <tr key={row.stars}>
                  <th scope="row">{row.stars} ★</th>
                  <td>
                    <div className="rating-bar-track" aria-hidden="true">
                      <div className="rating-bar-fill" style={{ width: `${pct}%` }} />
                    </div>
                  </td>
                  <td className="rating-count-cell">
                    {row.count} ({pct}%)
                  </td>
                </tr>
              )
            })}
          </tbody>
        </table>
      </div>

      {error ? (
        <div className="alert alert-error" style={{ marginTop: '0.75rem' }}>
          <span>{error}</span>
        </div>
      ) : null}

      {loading ? (
        <p className="cell-sub" style={{ marginTop: '0.85rem' }}>
          Loading verified customer reviews...
        </p>
      ) : reviews.length === 0 ? (
        <p className="cell-sub" style={{ marginTop: '0.85rem' }}>
          No individual customer reviews submitted for this product yet.
        </p>
      ) : (
        <ul className="reviews-list" role="list">
          {reviews.map((rev) => (
            <li key={rev.id} className="review-item">
              <div className="review-header">
                <div style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', flexWrap: 'wrap' }}>
                  <strong style={{ fontSize: '0.88rem' }}>
                    {rev.reviewer_name || 'Verified Buyer'}
                  </strong>
                  {rev.is_verified_purchase ? (
                    <span className="verified-badge">Verified Purchase</span>
                  ) : null}
                  <StarRatingMeter value={rev.rating} count={1} large showEmptyText={false} />
                </div>
                <span className="cell-sub">{formatDateTime(rev.created_at)}</span>
              </div>
              {rev.review_text ? (
                <p style={{ margin: '0.45rem 0 0', fontSize: '0.88rem', color: 'var(--text-secondary)' }}>
                  {rev.review_text}
                </p>
              ) : null}
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

