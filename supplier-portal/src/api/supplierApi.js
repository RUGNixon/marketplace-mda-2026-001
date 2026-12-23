import { supabase } from '../lib/supabase'

/* ============================================================================
 * 1. PROFILE & ONBOARDING
 * ========================================================================== */
export async function registerSupplierProfile(payload) {
  const { data, error } = await supabase.rpc('register_supplier_profile', {
    p_business_name: payload.businessName,
    p_business_description: payload.businessDescription || null,
    p_business_phone: payload.businessPhone || null,
    p_business_email: payload.businessEmail || null,
    p_business_address: payload.businessAddress || null,
  })
  if (error) throw error
  return data
}

export async function updateSupplierAccount({ userId, supplierId, account, business }) {
  const [userRes, profileRes] = await Promise.all([
    supabase
      .from('users')
      .update({
        full_name: account.fullName.trim(),
        phone_number: account.phoneNumber?.trim() || null,
      })
      .eq('id', userId)
      .select('id, full_name, email, phone_number, role, is_active')
      .single(),
    supabase
      .from('supplier_profiles')
      .update({
        business_name: business.businessName.trim(),
        business_description: business.businessDescription?.trim() || null,
        business_phone: business.businessPhone?.trim() || null,
        business_email: business.businessEmail?.trim() || null,
        business_address: business.businessAddress?.trim() || null,
        logo_url: business.logoUrl?.trim() || null,
      })
      .eq('id', supplierId)
      .select('*')
      .single(),
  ])

  if (userRes.error) throw userRes.error
  if (profileRes.error) throw profileRes.error

  return { user: userRes.data, supplierProfile: profileRes.data }
}

export async function uploadSupplierLogo(supplierId, file) {
  const ext = file.name.split('.').pop()?.toLowerCase() || 'png'
  const filePath = `${supplierId}/logo-${Date.now()}.${ext}`

  const { error: uploadError } = await supabase.storage
    .from('supplier-logos')
    .upload(filePath, file, { upsert: true })

  if (uploadError) throw uploadError

  const { data } = supabase.storage.from('supplier-logos').getPublicUrl(filePath)
  return data.publicUrl
}

/* ============================================================================
 * 2. DASHBOARD OVERVIEW & NOTIFICATIONS
 * ========================================================================== */
export async function fetchSupplierDashboard(supplierId, userId) {
  const [productsRes, subOrdersRes, notificationsRes] = await Promise.all([
    supabase
      .from('products')
      .select('id, name, price, currency, stock_quantity, rating_avg, rating_count, status, is_active, updated_at')
      .eq('supplier_id', supplierId)
      .order('stock_quantity', { ascending: true }),
    supabase.rpc('get_supplier_sub_orders'),
    supabase
      .from('notifications')
      .select('*')
      .eq('user_id', userId)
      .order('created_at', { ascending: false })
      .limit(8),
  ])

  const firstError = productsRes.error || subOrdersRes.error || notificationsRes.error
  if (firstError) throw firstError

  const products = productsRes.data || []
  const subOrders = subOrdersRes.data || []

  const totalSales = subOrders
    .filter((so) => so.status !== 'cancelled' && so.payment_status === 'successful')
    .reduce((sum, so) => sum + Number(so.subtotal || 0), 0)

  const grossSubOrderValue = subOrders
    .filter((so) => so.status !== 'cancelled')
    .reduce((sum, so) => sum + Number(so.subtotal || 0), 0)

  const totalRatings = products.reduce((sum, p) => sum + (Number(p.rating_count) || 0), 0)
  const weightedRatingPoints = products.reduce(
    (sum, p) => sum + (Number(p.rating_avg) || 0) * (Number(p.rating_count) || 0),
    0
  )
  const storeRatingAvg =
    totalRatings > 0 ? Math.round((weightedRatingPoints / totalRatings) * 100) / 100 : 0

  return {
    metrics: {
      totalSales,
      grossSubOrderValue,
      totalOrders: subOrders.length,
      incomingOrders: subOrders.filter((so) =>
        ['pending', 'confirmed', 'processing', 'shipped'].includes(so.status)
      ).length,
      deliveredOrders: subOrders.filter((so) => so.status === 'delivered').length,
      totalProducts: products.length,
      approvedProducts: products.filter((p) => p.status === 'approved').length,
      pendingProducts: products.filter((p) => p.status === 'pending').length,
      rejectedProducts: products.filter((p) => p.status === 'rejected').length,
      lowStockCount: products.filter((p) => p.stock_quantity <= 5 && p.status !== 'archived').length,
      storeRatingAvg,
      totalRatings,
    },
    lowStockProducts: products.filter((p) => p.stock_quantity <= 5 && p.status !== 'archived').slice(0, 6),
    recentOrders: subOrders.slice(0, 6),
    notifications: notificationsRes.data || [],
  }
}

export async function fetchSupplierNotifications(userId) {
  const { data, error } = await supabase
    .from('notifications')
    .select('*')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
    .limit(50)
  if (error) throw error
  return data || []
}

export async function markNotificationRead(notificationId) {
  const { error } = await supabase
    .from('notifications')
    .update({ is_read: true, read_at: new Date().toISOString() })
    .eq('id', notificationId)
  if (error) throw error
}

export async function markAllNotificationsRead(userId) {
  const { error } = await supabase
    .from('notifications')
    .update({ is_read: true, read_at: new Date().toISOString() })
    .eq('user_id', userId)
    .eq('is_read', false)
  if (error) throw error
}

/* ============================================================================
 * 3. PRODUCTS & INVENTORY
 * ========================================================================== */
export async function fetchActiveCategories() {
  const { data, error } = await supabase
    .from('categories')
    .select('id, name, slug, parent_id')
    .eq('is_active', true)
    .order('sort_order', { ascending: true })
    .order('name', { ascending: true })
  if (error) throw error
  return data || []
}

export async function fetchSupplierProducts(supplierId, { status = 'all', search = '' } = {}) {
  let query = supabase
    .from('products')
    .select(
      'id, supplier_id, category_id, name, slug, sku, description, unit, price, currency, stock_quantity, rating_avg, rating_count, rating_1_count, rating_2_count, rating_3_count, rating_4_count, rating_5_count, status, rejection_reason, reviewed_at, is_active, created_at, updated_at, category:category_id(id, name), images:product_images(id, image_url, is_primary, sort_order)'
    )
    .eq('supplier_id', supplierId)
    .order('created_at', { ascending: false })

  if (status !== 'all') {
    query = query.eq('status', status)
  }

  const { data, error } = await query
  if (error) throw error

  const term = search.trim().toLowerCase()
  if (!term) return data || []

  return (data || []).filter((p) =>
    [p.name, p.sku, p.category?.name].filter(Boolean).join(' ').toLowerCase().includes(term)
  )
}

export async function uploadProductImage(supplierId, file) {
  const ext = file.name.split('.').pop()?.toLowerCase() || 'jpg'
  const filePath = `${supplierId}/${Date.now()}-${Math.random().toString(36).slice(2, 8)}.${ext}`

  const { error: uploadError } = await supabase.storage
    .from('product-images')
    .upload(filePath, file, { upsert: true })

  if (uploadError) throw uploadError

  const { data } = supabase.storage.from('product-images').getPublicUrl(filePath)
  return data.publicUrl
}

export async function saveSupplierProduct({ supplierId, productId, payload, images }) {
  const record = {
    supplier_id: supplierId,
    category_id: payload.category_id || null,
    name: payload.name.trim(),
    slug: payload.slug?.trim() || null,
    sku: payload.sku?.trim() || null,
    description: payload.description?.trim() || null,
    unit: payload.unit?.trim() || 'piece',
    price: Number(payload.price),
    currency: payload.currency || 'RWF',
    stock_quantity: Number(payload.stock_quantity ?? 0),
    is_active: Boolean(payload.is_active),
  }

  let savedProduct
  if (productId) {
    // Allow resubmission if previously rejected and supplier chose resubmit
    if (payload.resubmit) {
      record.status = 'pending'
    }
    const { data, error } = await supabase
      .from('products')
      .update(record)
      .eq('id', productId)
      .eq('supplier_id', supplierId)
      .select()
      .single()
    if (error) throw error
    savedProduct = data
  } else {
    const { data, error } = await supabase
      .from('products')
      .insert({ ...record, status: 'pending' })
      .select()
      .single()
    if (error) throw error
    savedProduct = data
  }

  // Sync product_images cleanly (partial unique index allows at most one is_primary=TRUE)
  if (Array.isArray(images)) {
    const { error: delError } = await supabase
      .from('product_images')
      .delete()
      .eq('product_id', savedProduct.id)
    if (delError) throw delError

    if (images.length > 0) {
      const hasPrimary = images.some((img) => img.is_primary)
      const rows = images.map((img, idx) => ({
        product_id: savedProduct.id,
        image_url: img.image_url,
        is_primary: hasPrimary ? Boolean(img.is_primary) : idx === 0,
        sort_order: idx,
      }))
      const { error: insError } = await supabase.from('product_images').insert(rows)
      if (insError) throw insError
    }
  }

  return savedProduct
}

export async function deleteSupplierProduct(supplierId, productId) {
  const { error } = await supabase
    .from('products')
    .delete()
    .eq('id', productId)
    .eq('supplier_id', supplierId)
  if (error) throw error
}

export async function updateProductStock({ supplierId, productId, stockQuantity, isActive }) {
  const payload = {
    stock_quantity: Math.max(0, Number(stockQuantity)),
  }
  if (typeof isActive === 'boolean') {
    payload.is_active = isActive
  }
  const { data, error } = await supabase
    .from('products')
    .update(payload)
    .eq('id', productId)
    .eq('supplier_id', supplierId)
    .select('id, stock_quantity, is_active')
    .single()
  if (error) throw error
  return data
}

/* ============================================================================
 * 4. SUPPLIER ORDERS (ISOLATED SUB-ORDERS)
 * ========================================================================== */
export async function fetchSupplierOrders({ tab = 'incoming', search = '' } = {}) {
  const { data, error } = await supabase.rpc('get_supplier_sub_orders')
  if (error) throw error

  const incomingSet = new Set(['pending', 'confirmed', 'processing', 'shipped'])
  const historySet = new Set(['delivered', 'cancelled'])
  const term = search.trim().toLowerCase()

  return (data || []).filter((so) => {
    if (tab === 'incoming' && !incomingSet.has(so.status)) return false
    if (tab === 'history' && !historySet.has(so.status)) return false
    if (!term) return true
    const itemsText = (so.items || []).map((i) => i.product_name_snapshot).join(' ')
    return [so.sub_order_number, so.order_number, so.customer_name, so.delivery_phone, itemsText]
      .filter(Boolean)
      .join(' ')
      .toLowerCase()
      .includes(term)
  })
}

export async function updateSupplierSubOrder({
  subOrderId,
  supplierId,
  status,
  trackingNumber,
  cancellationReason,
}) {
  const payload = { status }
  if (trackingNumber !== undefined) {
    payload.tracking_number = trackingNumber?.trim() || null
  }
  if (status === 'cancelled') {
    payload.cancellation_reason = cancellationReason?.trim() || null
  }

  const { data, error } = await supabase
    .from('sub_orders')
    .update(payload)
    .eq('id', subOrderId)
    .eq('supplier_id', supplierId)
    .select()
    .single()

  if (error) throw error
  return data
}



export async function fetchSupplierProductRatings(productId) {
  const { data, error } = await supabase
    .from('product_ratings')
    .select(
      'id, product_id, customer_id, reviewer_name, rating, review_text, is_verified_purchase, created_at, updated_at'
    )
    .eq('product_id', productId)
    .order('created_at', { ascending: false })
    .limit(50)

  if (error) throw error
  return data || []
}
