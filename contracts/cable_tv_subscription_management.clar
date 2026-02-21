;; title: cable_tv_subscription_management
;; version: 1.0.0
;; summary: Smart contract for Cable TV Subscription Management

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-PLAN u400)
(define-constant ERR-ALREADY-SUBSCRIBED u409)
(define-constant ERR-INSUFFICIENT-BALANCE u402)

(define-map subscriptions
  { customer-id: principal }
  {
    plan-id: uint,
    status: (string-ascii 10),
    created-at: uint,
    expires-at: uint,
    monthly-cost: uint
  }
)

(define-map plans
  { plan-id: uint }
  {
    name: (string-ascii 30),
    channels: uint,
    monthly-cost: uint,
    description: (string-ascii 100)
  }
)

(define-map customer-balance
  { customer-id: principal }
  { balance: uint }
)

(define-data-var next-plan-id uint u1)
(define-data-var admin-address principal tx-sender)

(define-public (create-plan (name (string-ascii 30)) (channels uint) (cost uint) (description (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender (var-get admin-address)) (err ERR-UNAUTHORIZED))
    (let ((plan-id (var-get next-plan-id)))
      (map-set plans { plan-id: plan-id } { name: name, channels: channels, monthly-cost: cost, description: description })
      (var-set next-plan-id (+ plan-id u1))
      (ok plan-id)
    )
  )
)

(define-public (subscribe (customer-id principal) (plan-id uint))
  (let ((plan (map-get? plans { plan-id: plan-id })))
    (asserts! (is-some plan) (err ERR-NOT-FOUND))
    (asserts! (is-none (map-get? subscriptions { customer-id: customer-id })) (err ERR-ALREADY-SUBSCRIBED))
    (let ((plan-data (unwrap! plan (err ERR-NOT-FOUND))))
      (map-set subscriptions
        { customer-id: customer-id }
        {
          plan-id: plan-id,
          status: "active",
          created-at: burn-block-height,
          expires-at: (+ burn-block-height u2592000),
          monthly-cost: (get monthly-cost plan-data)
        }
      )
      (ok true)
    )
  )
)

(define-public (cancel-subscription (customer-id principal))
  (let ((subscription (map-get? subscriptions { customer-id: customer-id })))
    (asserts! (is-some subscription) (err ERR-NOT-FOUND))
    (asserts! (or (is-eq tx-sender customer-id) (is-eq tx-sender (var-get admin-address))) (err ERR-UNAUTHORIZED))
    (map-set subscriptions
      { customer-id: customer-id }
      (merge (unwrap! subscription (err ERR-NOT-FOUND)) { status: "cancelled" })
    )
    (ok true)
  )
)

(define-public (add-balance (customer-id principal) (amount uint))
  (let ((current-balance (default-to u0 (get balance (map-get? customer-balance { customer-id: customer-id })))))
    (map-set customer-balance { customer-id: customer-id } { balance: (+ current-balance amount) })
    (ok true)
  )
)

(define-public (renew-subscription (customer-id principal))
  (let ((subscription (map-get? subscriptions { customer-id: customer-id })) (balance (map-get? customer-balance { customer-id: customer-id })))
    (asserts! (is-some subscription) (err ERR-NOT-FOUND))
    (let ((sub-data (unwrap! subscription (err ERR-NOT-FOUND))))
      (asserts! (>= (default-to u0 (get balance balance)) (get monthly-cost sub-data)) (err ERR-INSUFFICIENT-BALANCE))
      (map-set subscriptions
        { customer-id: customer-id }
        (merge sub-data { expires-at: (+ (get expires-at sub-data) u2592000) })
      )
      (ok true)
    )
  )
)

(define-read-only (get-subscription (customer-id principal))
  (map-get? subscriptions { customer-id: customer-id })
)

(define-read-only (get-plan (plan-id uint))
  (map-get? plans { plan-id: plan-id })
)

(define-read-only (get-customer-balance (customer-id principal))
  (map-get? customer-balance { customer-id: customer-id })
)
