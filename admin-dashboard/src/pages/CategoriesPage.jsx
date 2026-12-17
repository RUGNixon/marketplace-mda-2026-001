import { useCallback, useState } from 'react'
import { AlertCircle, Edit3, FolderTree, Plus, RefreshCw, Trash2, Upload } from 'lucide-react'
import {
  deleteCategory,
  fetchCategories,
  saveCategory,
  uploadCategoryImage,
} from '../api/adminApi'
import { ModalDialog } from '../components/ModalDialog'
import { StatusBadge } from '../components/StatusBadge'
import { useAdminResource } from '../hooks/useAdminResource'
import { formatDateTime, formatError, slugify } from '../utils/format'

const EMPTY_FORM = {
  name: '',
  slug: '',
  description: '',
  parent_id: '',
  image_url: '',
  sort_order: 0,
  is_active: true,
}

export function CategoriesPage() {
  const [search, setSearch] = useState('')
  const [feedback, setFeedback] = useState('')

  const [formOpen, setFormOpen] = useState(false)
  const [editingCategory, setEditingCategory] = useState(null)
  const [form, setForm] = useState(EMPTY_FORM)
  const [slugTouched, setSlugTouched] = useState(false)
  const [uploading, setUploading] = useState(false)
  const [saving, setSaving] = useState(false)

  const [deleteTarget, setDeleteTarget] = useState(null)

  const fetcher = useCallback(() => fetchCategories(), [])
  const {
    data: categories,
    loading,
    error,
    setError,
    reload: load,
  } = useAdminResource(fetcher, [])

  const openCreate = () => {
    setEditingCategory(null)
    setForm(EMPTY_FORM)
    setSlugTouched(false)
    setFormOpen(true)
  }

  const openEdit = (cat) => {
    setEditingCategory(cat)
    setForm({
      name: cat.name,
      slug: cat.slug,
      description: cat.description || '',
      parent_id: cat.parent_id || '',
      image_url: cat.image_url || '',
      sort_order: cat.sort_order ?? 0,
      is_active: Boolean(cat.is_active),
    })
    setSlugTouched(true)
    setFormOpen(true)
  }

  const handleNameChange = (value) => {
    setForm((prev) => ({
      ...prev,
      name: value,
      slug: slugTouched ? prev.slug : slugify(value),
    }))
  }

  const handleImageUpload = async (e) => {
    const file = e.target.files?.[0]
    if (!file) return
    setUploading(true)
    setError('')
    try {
      const url = await uploadCategoryImage(file)
      setForm((prev) => ({ ...prev, image_url: url }))
    } catch (err) {
      setError(formatError(err))
    } finally {
      setUploading(false)
    }
  }

  const handleSave = async (e) => {
    e.preventDefault()
    setSaving(true)
    setError('')
    setFeedback('')
    try {
      await saveCategory(editingCategory?.id || null, form)
      setFormOpen(false)
      setFeedback(editingCategory ? `Category "${form.name}" updated.` : `Category "${form.name}" created.`)
      await load()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setSaving(false)
    }
  }

  const confirmDelete = async () => {
    if (!deleteTarget) return
    const target = deleteTarget
    setDeleteTarget(null)
    setError('')
    setFeedback('')
    try {
      await deleteCategory(target.id)
      setFeedback(`Category "${target.name}" deleted.`)
      await load()
    } catch (err) {
      setError(formatError(err))
    }
  }

  const parentNameMap = new Map(categories.map((c) => [c.id, c.name]))
  const filtered = categories.filter((c) => {
    const term = search.trim().toLowerCase()
    if (!term) return true
    return [c.name, c.slug, c.description].filter(Boolean).join(' ').toLowerCase().includes(term)
  })

  return (
    <>
      <div className="page-toolbar">
        <search className="search-bar">
          <label htmlFor="category-search" className="visually-hidden">
            Search categories
          </label>
          <input
            id="category-search"
            type="search"
            className="input"
            style={{ width: '250px' }}
            placeholder="Search category name or slug..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
          <button type="button" className="btn btn-secondary" onClick={load} disabled={loading}>
            <RefreshCw size={16} aria-hidden="true" />
            <span>Refresh</span>
          </button>
        </search>

        <button type="button" className="btn btn-primary" onClick={openCreate}>
          <Plus size={16} aria-hidden="true" />
          <span>New Category</span>
        </button>
      </div>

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
        <div className="table-wrap">
          {loading ? (
            <div className="empty-state">Loading categories...</div>
          ) : filtered.length === 0 ? (
            <div className="empty-state">No categories found.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Category</th>
                  <th>Slug</th>
                  <th>Parent</th>
                  <th>Order</th>
                  <th>Status</th>
                  <th>Updated</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {filtered.map((cat) => (
                  <tr key={cat.id}>
                    <td>
                      <div className="media-cell">
                        {cat.image_url ? (
                          <img src={cat.image_url} alt="" className="thumb" />
                        ) : (
                          <div className="thumb-placeholder">
                            <FolderTree size={18} aria-hidden="true" />
                          </div>
                        )}
                        <div>
                          <div className="cell-title">{cat.name}</div>
                          {cat.description ? <div className="cell-sub">{cat.description}</div> : null}
                        </div>
                      </div>
                    </td>
                    <td className="mono">{cat.slug}</td>
                    <td>{cat.parent_id ? parentNameMap.get(cat.parent_id) || '—' : 'Top level'}</td>
                    <td className="num">{cat.sort_order}</td>
                    <td>
                      <StatusBadge status={cat.is_active ? 'active' : 'inactive'} />
                    </td>
                    <td className="cell-sub">{formatDateTime(cat.updated_at)}</td>
                    <td>
                      <div className="actions-row">
                        <button
                          type="button"
                          className="btn btn-secondary btn-sm"
                          onClick={() => openEdit(cat)}
                        >
                          <Edit3 size={14} aria-hidden="true" />
                          <span>Edit</span>
                        </button>
                        <button
                          type="button"
                          className="btn btn-danger btn-sm"
                          onClick={() => setDeleteTarget(cat)}
                        >
                          <Trash2 size={14} aria-hidden="true" />
                          <span>Delete</span>
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </section>

      <ModalDialog
        open={formOpen}
        onClose={() => setFormOpen(false)}
        title={editingCategory ? `Edit "${editingCategory.name}"` : 'Create Category'}
        closedby="closerequest"
      >
        <form onSubmit={handleSave}>
          <div className="form-field">
            <label htmlFor="cat-name">
              Category name <span aria-hidden="true">*</span>
            </label>
            <input
              id="cat-name"
              name="name"
              type="text"
              className="input"
              required
              autoFocus
              value={form.name}
              onChange={(e) => handleNameChange(e.target.value)}
            />
          </div>

          <div className="form-field">
            <label htmlFor="cat-slug">
              Slug <span aria-hidden="true">*</span>
            </label>
            <input
              id="cat-slug"
              name="slug"
              type="text"
              className="input mono"
              required
              pattern="[a-z0-9\-]+"
              value={form.slug}
              onChange={(e) => {
                setSlugTouched(true)
                setForm((prev) => ({ ...prev, slug: e.target.value }))
              }}
            />
            <span className="form-hint">Lowercase letters, numbers, and hyphens only.</span>
          </div>

          <div className="form-field">
            <label htmlFor="cat-parent">Parent category</label>
            <select
              id="cat-parent"
              name="parent_id"
              className="select"
              value={form.parent_id}
              onChange={(e) => setForm((prev) => ({ ...prev, parent_id: e.target.value }))}
            >
              <option value="">None (top-level category)</option>
              {categories
                .filter((c) => c.id !== editingCategory?.id)
                .map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
            </select>
          </div>

          <div className="form-field">
            <label htmlFor="cat-description">Description</label>
            <textarea
              id="cat-description"
              name="description"
              className="textarea"
              value={form.description}
              onChange={(e) => setForm((prev) => ({ ...prev, description: e.target.value }))}
            />
          </div>

          <div className="form-field">
            <label htmlFor="cat-image-url">Category image URL</label>
            <input
              id="cat-image-url"
              name="image_url"
              type="url"
              className="input"
              value={form.image_url}
              onChange={(e) => setForm((prev) => ({ ...prev, image_url: e.target.value }))}
              placeholder="https://..."
            />
            <div style={{ marginTop: '0.4rem', display: 'flex', alignItems: 'center', gap: '0.75rem' }}>
              <label htmlFor="cat-image-file" className="btn btn-secondary btn-sm">
                <Upload size={14} aria-hidden="true" />
                <span>{uploading ? 'Uploading...' : 'Upload to Storage'}</span>
              </label>
              <input
                id="cat-image-file"
                type="file"
                accept="image/*"
                className="visually-hidden"
                disabled={uploading}
                onChange={handleImageUpload}
              />
              {form.image_url ? <img src={form.image_url} alt="Preview" className="thumb" /> : null}
            </div>
          </div>

          <div className="detail-grid">
            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="cat-sort-order">Sort order</label>
              <input
                id="cat-sort-order"
                name="sort_order"
                type="number"
                className="input"
                value={form.sort_order}
                onChange={(e) => setForm((prev) => ({ ...prev, sort_order: e.target.value }))}
              />
            </div>

            <div className="form-field" style={{ marginBottom: 0 }}>
              <label>Visibility</label>
              <div className="checkbox-row">
                <input
                  id="cat-active"
                  name="is_active"
                  type="checkbox"
                  checked={form.is_active}
                  onChange={(e) => setForm((prev) => ({ ...prev, is_active: e.target.checked }))}
                />
                <label htmlFor="cat-active" style={{ fontWeight: 500 }}>
                  Active in catalog
                </label>
              </div>
            </div>
          </div>

          <div className="actions-row" style={{ justifyContent: 'flex-end', marginTop: '1.25rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setFormOpen(false)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={saving || uploading}>
              {saving ? 'Saving...' : editingCategory ? 'Save changes' : 'Create category'}
            </button>
          </div>
        </form>
      </ModalDialog>

      <ModalDialog
        open={Boolean(deleteTarget)}
        onClose={() => setDeleteTarget(null)}
        title={`Delete "${deleteTarget?.name}"?`}
      >
        <p style={{ marginTop: 0 }}>
          Products assigned to this category will become uncategorized (`category_id = NULL`). This action
          cannot be undone.
        </p>
        <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
          <button type="button" className="btn btn-secondary" autoFocus onClick={() => setDeleteTarget(null)}>
            Cancel
          </button>
          <button type="button" className="btn btn-danger" onClick={confirmDelete}>
            Delete category
          </button>
        </div>
      </ModalDialog>
    </>
  )
}
