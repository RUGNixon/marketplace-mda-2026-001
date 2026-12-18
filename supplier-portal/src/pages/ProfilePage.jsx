import { useState } from 'react'
import { AlertCircle, Store, Upload } from 'lucide-react'
import { updateSupplierAccount, uploadSupplierLogo } from '../api/supplierApi'
import { StatusBadge } from '../components/StatusBadge'
import { useAuth } from '../context/useAuth'
import { formatDateTime, formatError } from '../utils/format'

export function ProfilePage() {
  const { user, supplierProfile, setUser, setSupplierProfile } = useAuth()

  const [account, setAccount] = useState({
    fullName: user?.full_name || '',
    phoneNumber: user?.phone_number || '',
  })
  const [business, setBusiness] = useState({
    businessName: supplierProfile?.business_name || '',
    businessDescription: supplierProfile?.business_description || '',
    businessPhone: supplierProfile?.business_phone || '',
    businessEmail: supplierProfile?.business_email || '',
    businessAddress: supplierProfile?.business_address || '',
    logoUrl: supplierProfile?.logo_url || '',
  })

  const [uploadingLogo, setUploadingLogo] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [feedback, setFeedback] = useState('')

  const handleLogoUpload = async (e) => {
    const file = e.target.files?.[0]
    if (!file) return
    setUploadingLogo(true)
    setError('')
    try {
      const publicUrl = await uploadSupplierLogo(supplierProfile.id, file)
      setBusiness((prev) => ({ ...prev, logoUrl: publicUrl }))
    } catch (err) {
      setError(formatError(err))
    } finally {
      setUploadingLogo(false)
    }
  }

  const handleSubmit = async (e) => {
    e.preventDefault()
    setSaving(true)
    setError('')
    setFeedback('')
    try {
      const updated = await updateSupplierAccount({
        userId: user.id,
        supplierId: supplierProfile.id,
        account,
        business,
      })
      setUser(updated.user)
      setSupplierProfile(updated.supplierProfile)
      setFeedback('Account and business profile saved.')
    } catch (err) {
      setError(formatError(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <>
      {error ? (
        <div className="alert alert-error" role="status" aria-live="polite">
          <AlertCircle size={18} aria-hidden="true" />
          <span>{error}</span>
        </div>
      ) : null}

      {feedback ? (
        <div className="alert alert-success" role="status" aria-live="polite">
          <span>{feedback}</span>
        </div>
      ) : null}

      <section className="card">
        <div className="card-header">
          <h2 className="card-title">Store Verification Status</h2>
          <StatusBadge status={supplierProfile?.status} />
        </div>
        <div className="card-body">
          <div className="detail-grid" style={{ marginBottom: 0 }}>
            <div className="detail-item">
              <div className="detail-label">Account Role</div>
              <div className="detail-value">{user?.role}</div>
            </div>
            <div className="detail-item">
              <div className="detail-label">Login Email</div>
              <div className="detail-value">{user?.email}</div>
            </div>
            <div className="detail-item">
              <div className="detail-label">Applied On</div>
              <div className="detail-value">{formatDateTime(supplierProfile?.created_at)}</div>
            </div>
            <div className="detail-item">
              <div className="detail-label">Last Reviewed</div>
              <div className="detail-value">{formatDateTime(supplierProfile?.reviewed_at)}</div>
            </div>
          </div>
        </div>
      </section>

      <section className="card">
        <div className="card-header">
          <h2 className="card-title">Account & Business Details</h2>
        </div>
        <div className="card-body">
          <form onSubmit={handleSubmit}>
            <div className="detail-grid" style={{ marginBottom: '1rem' }}>
              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="prof-full-name">
                  Owner full name <span aria-hidden="true">*</span>
                </label>
                <input
                  id="prof-full-name"
                  name="full_name"
                  type="text"
                  className="input"
                  autoComplete="name"
                  required
                  value={account.fullName}
                  onChange={(e) => setAccount((p) => ({ ...p, fullName: e.target.value }))}
                />
              </div>

              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="prof-personal-phone">Personal phone</label>
                <input
                  id="prof-personal-phone"
                  name="phone_number"
                  type="tel"
                  className="input"
                  autoComplete="tel"
                  value={account.phoneNumber}
                  onChange={(e) => setAccount((p) => ({ ...p, phoneNumber: e.target.value }))}
                />
              </div>
            </div>

            <div className="form-field">
              <label htmlFor="prof-business-name">
                Business / Store name <span aria-hidden="true">*</span>
              </label>
              <input
                id="prof-business-name"
                name="business_name"
                type="text"
                className="input"
                required
                value={business.businessName}
                onChange={(e) => setBusiness((p) => ({ ...p, businessName: e.target.value }))}
              />
            </div>

            <div className="detail-grid" style={{ marginBottom: '1rem' }}>
              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="prof-biz-phone">Business phone</label>
                <input
                  id="prof-biz-phone"
                  name="business_phone"
                  type="tel"
                  className="input"
                  value={business.businessPhone}
                  onChange={(e) => setBusiness((p) => ({ ...p, businessPhone: e.target.value }))}
                />
              </div>

              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="prof-biz-email">Business contact email</label>
                <input
                  id="prof-biz-email"
                  name="business_email"
                  type="email"
                  className="input"
                  value={business.businessEmail}
                  onChange={(e) => setBusiness((p) => ({ ...p, businessEmail: e.target.value }))}
                />
              </div>
            </div>

            <div className="form-field">
              <label htmlFor="prof-biz-address">Business address</label>
              <input
                id="prof-biz-address"
                name="business_address"
                type="text"
                className="input"
                autoComplete="street-address"
                value={business.businessAddress}
                onChange={(e) => setBusiness((p) => ({ ...p, businessAddress: e.target.value }))}
              />
            </div>

            <div className="form-field">
              <label htmlFor="prof-biz-desc">Business description</label>
              <textarea
                id="prof-biz-desc"
                name="business_description"
                className="textarea"
                value={business.businessDescription}
                onChange={(e) => setBusiness((p) => ({ ...p, businessDescription: e.target.value }))}
              />
            </div>

            <div className="form-field">
              <label htmlFor="prof-logo-url">Store logo</label>
              <div className="media-cell" style={{ marginBottom: '0.5rem' }}>
                {business.logoUrl ? (
                  <img src={business.logoUrl} alt="Store logo" className="thumb" />
                ) : (
                  <div className="thumb-placeholder">
                    <Store size={18} aria-hidden="true" />
                  </div>
                )}
                <input
                  id="prof-logo-url"
                  name="logo_url"
                  type="url"
                  className="input"
                  value={business.logoUrl}
                  onChange={(e) => setBusiness((p) => ({ ...p, logoUrl: e.target.value }))}
                  placeholder="https://..."
                />
              </div>
              <div>
                <label htmlFor="prof-logo-file" className="btn btn-secondary btn-sm">
                  <Upload size={14} aria-hidden="true" />
                  <span>{uploadingLogo ? 'Uploading logo...' : 'Upload Logo Image'}</span>
                </label>
                <input
                  id="prof-logo-file"
                  type="file"
                  accept="image/*"
                  className="visually-hidden"
                  disabled={uploadingLogo}
                  onChange={handleLogoUpload}
                />
              </div>
            </div>

            <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
              <button type="submit" className="btn btn-primary" disabled={saving || uploadingLogo}>
                {saving ? 'Saving profile...' : 'Save Changes'}
              </button>
            </div>
          </form>
        </div>
      </section>
    </>
  )
}

