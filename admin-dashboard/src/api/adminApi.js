import { supabase } from '../lib/supabase'

/**
 * Send an in-app notification to a user (best effort; does not block admin action if insert fails).
 */
async function createNotification({ userId, type, title, message, referenceType, referenceId }) {
  if (!userId) return
  await supabase.from('notifications').insert({
    user_id: userId,
    type,
    title,
    message,
    reference_type: referenceType,
    reference_id: referenceId,
  })
}

/* ============================================================================
 * 1. DASHBOARD OVERVIEW
 * ========================================================================== */
export async function fetchOverviewData() {
  const [
    suppliersRes,
    productsRes,
    customersRes,
    ordersRes,
    pendingSuppliersRes,
    pendingProductsRes,
    recentOrdersRes,
  ] = await Promise.all([
    supabase.from('supplier_profiles').select('id, status'),
    supabase.from('products').select('id, status, is_active'),
    supabase.from('users').select('id, is_active').eq('role', 'customer'),
    supabase.from('orders').select('id, total_amount, currency, overall_status, payment_status'),
    supabase
      .from('supplier_profiles')
      .select('id, business_name, status, created_at, users:user_id(full_name, email)')
      .eq('status', 'pending')
      .order('created_at', { ascending: false })
      .limit(5),
    supabase
      .from('products')
      .select('id, name, price, currency, created_at, supplier_profiles(business_name)')
      .eq('status', 'pending')
      .order('created_at', { ascending: false })
      .limit(5),
    supabase
      .from('orders')
      .select('id, order_number, total_amount, currency, overall_status, payment_status, created_at, users:customer_id(full_name, email)')
      .order('created_at', { ascending: false })
      .limit(8),
  ])

  const firstError =
    suppliersRes.error ||
    productsRes.error ||
    customersRes.error ||
    ordersRes.error ||
    pendingSuppliersRes.error ||
    pendingProductsRes.error ||
    recentOrdersRes.error

  if (firstError) throw firstError

  const suppliers = suppliersRes.data || []
  const products = productsRes.data || []
  const customers = customersRes.data || []
  const orders = ordersRes.data || []

  const paidRevenue = orders
    .filter((o) => o.payment_status === 'successful')
    .reduce((sum, o) => sum + Number(o.total_amount || 0), 0)

  const totalOrderVolume = orders.reduce((sum, o) => sum + Number(o.total_amount || 0), 0)

  return {
    metrics: {
      totalSuppliers: suppliers.length,
      approvedSuppliers: suppliers.filter((s) => s.status === 'approved').length,
      pendingSuppliers: suppliers.filter((s) => s.status === 'pending').length,
      suspendedSuppliers: suppliers.filter((s) => s.status === 'suspended').length,
      totalProducts: products.length,
      approvedProducts: products.filter((p) => p.status === 'approved' && p.is_active).length,
      pendingProducts: products.filter((p) => p.status === 'pending').length,
      totalCustomers: customers.length,
      activeCustomers: customers.filter((c) => c.is_active).length,
      totalOrders: orders.length,
      pendingOrders: orders.filter((o) => o.overall_status === 'pending').length,
      deliveredOrders: orders.filter((o) => o.overall_status === 'delivered').length,
      paidRevenue,
      totalOrderVolume,
    },
    pendingSuppliers: pendingSuppliersRes.data || [],
    pendingProducts: pendingProductsRes.data || [],
    recentOrders: recentOrdersRes.data || [],
  }
}

/* ============================================================================
 * 2. SUPPLIER MANAGEMENT
 * ========================================================================== */
export async function fetchSuppliers({ status = 'all', search = '' } = {}) {
  let query = supabase
    .from('supplier_profiles')
    .select(
      'id, user_id, business_name, business_description, business_phone, business_email, logo_url, business_address, status, rejection_reason, suspension_reason, reviewed_by, reviewed_at, created_at, updated_at, owner:user_id(id, full_name, email, phone_number, is_active)'
    )
    .order('created_at', { ascending: false })

  if (status !== 'all') {
    query = query.eq('status', status)
  }

  const { data, error } = await query
  if (error) throw error

  const term = search.trim().toLowerCase()
  if (!term) return data || []

  return (data || []).filter((s) => {
    const haystack = [
      s.business_name,
      s.business_email,
      s.business_phone,
      s.owner?.full_name,
      s.owner?.email,
    ]
      .filter(Boolean)
      .join(' ')
      .toLowerCase()
    return haystack.includes(term)
  })
}

export async function updateSupplierStatus({ supplier, nextStatus, reason = '', adminUserId }) {
  const payload = {
    status: nextStatus,
    reviewed_by: adminUserId,
    reviewed_at: new Date().toISOString(),
  }

  if (nextStatus === 'approved') {
    payload.rejection_reason = null
    payload.suspension_reason = null
  } else if (nextStatus === 'rejected') {
    payload.rejection_reason = reason.trim()
  } else if (nextStatus === 'suspended') {
    payload.suspension_reason = reason.trim()
  }

  const { data, error } = await supabase
    .from('supplier_profiles')
    .update(payload)
    .eq('id', supplier.id)
    .select()
    .single()

  if (error) throw error

  const statusMessages = {
    approved: `Your supplier account "${supplier.business_name}" has been approved and is now active.`,
    rejected: `Your supplier application "${supplier.business_name}" was rejected. Reason: ${reason.trim()}`,
    suspended: `Your supplier account "${supplier.business_name}" has been suspended. Reason: ${reason.trim()}`,
  }

  await createNotification({
    userId: supplier.user_id,
    type: 'supplier_status',
    title: `Supplier Account ${nextStatus.charAt(0).toUpperCase() + nextStatus.slice(1)}`,
    message: statusMessages[nextStatus] || `Supplier status updated to ${nextStatus}.`,
    referenceType: 'supplier_profile',
    referenceId: supplier.id,
  })

  return data
}

/* ============================================================================
 * 3. PRODUCT MODERATION
 * ========================================================================== */
export async function fetchProducts({ status = 'all', categoryId = 'all', search = '' } = {}) {
  let query = supabase
    .from('products')
    .select(
      'id, supplier_id, category_id, name, slug, sku, description, unit, price, currency, stock_quantity, status, rejection_reason, reviewed_by, reviewed_at, is_active, created_at, supplier:supplier_id(id, user_id, business_name, status), category:category_id(id, name), images:product_images(id, image_url, is_primary, sort_order)'
    )
    .order('created_at', { ascending: false })

  if (status !== 'all') {
    query = query.eq('status', status)
  }
  if (categoryId !== 'all') {
    query = query.eq('category_id', categoryId)
  }

  const { data, error } = await query
  if (error) throw error

  const term = search.trim().toLowerCase()
  if (!term) return data || []

  return (data || []).filter((p) => {
    const haystack = [p.name, p.sku, p.supplier?.business_name, p.category?.name]
      .filter(Boolean)
      .join(' ')
      .toLowerCase()
    return haystack.includes(term)
  })
}

export async function moderateProduct({ product, nextStatus, reason = '', isActive, adminUserId }) {
  const payload = {
    status: nextStatus,
    reviewed_by: adminUserId,
    reviewed_at: new Date().toISOString(),
  }

  if (typeof isActive === 'boolean') {
    payload.is_active = isActive
  }
  if (nextStatus === 'approved') {
    payload.rejection_reason = null
    payload.is_active = true
  } else if (nextStatus === 'rejected') {
    payload.rejection_reason = reason.trim()
  } else if (nextStatus === 'archived') {
    payload.is_active = false
  }

  const { data, error } = await supabase
    .from('products')
    .update(payload)
    .eq('id', product.id)
    .select()
    .single()

  if (error) throw error

  if (product.supplier?.user_id) {
    const message =
      nextStatus === 'approved'
        ? `Your product "${product.name}" has been approved and is live on the marketplace.`
        : nextStatus === 'rejected'
          ? `Your product "${product.name}" was rejected. Reason: ${reason.trim()}`
          : `Your product "${product.name}" status changed to ${nextStatus}.`

    await createNotification({
      userId: product.supplier.user_id,
      type: 'product_moderation',
      title: `Product ${nextStatus.charAt(0).toUpperCase() + nextStatus.slice(1)}`,
      message,
      referenceType: 'product',
      referenceId: product.id,
    })
  }

  return data
}

/* ============================================================================
 * 4. CATEGORY MANAGEMENT
 * ========================================================================== */
export async function fetchCategories() {
  const { data, error } = await supabase
    .from('categories')
    .select('id, name, slug, description, parent_id, image_url, sort_order, is_active, created_at, updated_at')
    .order('sort_order', { ascending: true })
    .order('name', { ascending: true })

  if (error) throw error
  return data || []
}

export async function uploadCategoryImage(file) {
  const ext = file.name.split('.').pop()?.toLowerCase() || 'png'
  const filePath = `categories/${Date.now()}-${Math.random().toString(36).slice(2, 8)}.${ext}`

  const { error: uploadError } = await supabase.storage
    .from('category-images')
    .upload(filePath, file, { upsert: true })

  if (uploadError) throw uploadError

  const { data } = supabase.storage.from('category-images').getPublicUrl(filePath)
  return data.publicUrl
}

export async function saveCategory(categoryId, payload) {
  const record = {
    name: payload.name.trim(),
    slug: payload.slug.trim(),
    description: payload.description?.trim() || null,
    parent_id: payload.parent_id || null,
    image_url: payload.image_url?.trim() || null,
    sort_order: Number(payload.sort_order ?? 0),
    is_active: Boolean(payload.is_active),
  }

  if (categoryId) {
    const { data, error } = await supabase
      .from('categories')
      .update(record)
      .eq('id', categoryId)
      .select()
      .single()
    if (error) throw error
    return data
  }

  const { data, error } = await supabase.from('categories').insert(record).select().single()
  if (error) throw error
  return data
}

export async function deleteCategory(categoryId) {
  const { error } = await supabase.from('categories').delete().eq('id', categoryId)
  if (error) throw error
}

/* ============================================================================
 * 5. CUSTOMER MANAGEMENT
 * ========================================================================== */
export async function fetchCustomers({ status = 'all', search = '' } = {}) {
  const [usersRes, ordersRes] = await Promise.all([
    supabase
      .from('users')
      .select('id, full_name, email, phone_number, role, is_active, created_at, updated_at')
      .eq('role', 'customer')
      .order('created_at', { ascending: false }),
    supabase.from('orders').select('id, customer_id, total_amount, payment_status'),
  ])

  if (usersRes.error) throw usersRes.error
  if (ordersRes.error) throw ordersRes.error

  const statsByCustomer = new Map()
  for (const order of ordersRes.data || []) {
    const entry = statsByCustomer.get(order.customer_id) || { orderCount: 0, totalSpent: 0 }
    entry.orderCount += 1
    if (order.payment_status === 'successful') {
      entry.totalSpent += Number(order.total_amount || 0)
    }
    statsByCustomer.set(order.customer_id, entry)
  }

  const term = search.trim().toLowerCase()
  return (usersRes.data || [])
    .map((u) => {
      const stats = statsByCustomer.get(u.id) || { orderCount: 0, totalSpent: 0 }
      return { ...u, ...stats }
    })
    .filter((u) => {
      if (status === 'active' && !u.is_active) return false
      if (status === 'inactive' && u.is_active) return false
      if (!term) return true
      return [u.full_name, u.email, u.phone_number].filter(Boolean).join(' ').toLowerCase().includes(term)
    })
}

export async function fetchCustomerDetails(customerId) {
  const [addressesRes, ordersRes] = await Promise.all([
    supabase
      .from('customer_addresses')
      .select('*')
      .eq('customer_id', customerId)
      .order('is_default', { ascending: false }),
    supabase
      .from('orders')
      .select('id, order_number, total_amount, currency, overall_status, payment_status, created_at')
      .eq('customer_id', customerId)
      .order('created_at', { ascending: false })
      .limit(10),
  ])

  if (addressesRes.error) throw addressesRes.error
  if (ordersRes.error) throw ordersRes.error

  return {
    addresses: addressesRes.data || [],
    orders: ordersRes.data || [],
  }
}

export async function toggleCustomerActive(customerId, isActive) {
  const { data, error } = await supabase
    .from('users')
    .update({ is_active: isActive })
    .eq('id', customerId)
    .select('id, is_active')
    .single()

  if (error) throw error
  return data
}

/* ============================================================================
 * 6. ORDER MANAGEMENT (MARKETPLACE-WIDE)
 * ========================================================================== */
export async function fetchOrders({ overallStatus = 'all', paymentStatus = 'all', search = '' } = {}) {
  let query = supabase
    .from('orders')
    .select(
      `
      id, order_number, customer_id, total_amount, currency, delivery_address, delivery_phone,
      overall_status, payment_status, payment_provider, notes, created_at, updated_at,
      customer:customer_id(id, full_name, email, phone_number),
      sub_orders(
        id, sub_order_number, supplier_id, subtotal, status, tracking_number, cancellation_reason,
        confirmed_at, shipped_at, delivered_at, cancelled_at,
        supplier:supplier_id(id, user_id, business_name),
        order_items(id, product_id, product_name_snapshot, product_image_snapshot, unit_price, quantity, line_total)
      ),
      payments(id, internal_reference, external_reference, provider, payer_phone, amount, currency, status, created_at)
    `
    )
    .order('created_at', { ascending: false })

  if (overallStatus !== 'all') {
    query = query.eq('overall_status', overallStatus)
  }
  if (paymentStatus !== 'all') {
    query = query.eq('payment_status', paymentStatus)
  }

  const { data, error } = await query
  if (error) throw error

  const term = search.trim().toLowerCase()
  if (!term) return data || []

  return (data || []).filter((o) => {
    const suppliers = (o.sub_orders || []).map((so) => so.supplier?.business_name).join(' ')
    const haystack = [
      o.order_number,
      o.delivery_phone,
      o.delivery_address,
      o.customer?.full_name,
      o.customer?.email,
      suppliers,
    ]
      .filter(Boolean)
      .join(' ')
      .toLowerCase()
    return haystack.includes(term)
  })
}

export async function updateSubOrderStatus({ subOrderId, status, trackingNumber, cancellationReason }) {
  const payload = { status }
  if (trackingNumber !== undefined) {
    payload.tracking_number = trackingNumber?.trim() || null
  }
  if (status === 'cancelled' && cancellationReason) {
    payload.cancellation_reason = cancellationReason.trim()
  }

  const { data, error } = await supabase
    .from('sub_orders')
    .update(payload)
    .eq('id', subOrderId)
    .select()
    .single()

  if (error) throw error
  return data
}

export async function updateOrderPaymentStatus({ orderId, paymentStatus }) {
  const { data, error } = await supabase
    .from('orders')
    .update({ payment_status: paymentStatus })
    .eq('id', orderId)
    .select()
    .single()

  if (error) throw error
  return data
}

