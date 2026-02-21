;; title: data_center_rack_space_leasing
;; version: 1.0.0
;; summary: Smart contract for Data Center Rack Space Leasing

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-LEASE u400)
(define-constant ERR-INSUFFICIENT-FUNDS u402)
(define-constant ERR-ALREADY-LEASED u409)

(define-data-var contract-owner principal tx-sender)
(define-data-var total-racks uint u0)
(define-data-var lease-counter uint u0)

(define-map racks { rack-id: uint } { location: (string-ascii 64), power-capacity: uint, cooling-capacity: uint, available: bool })

(define-map leases { lease-id: uint } { tenant: principal, rack-id: uint, monthly-price: uint, start-block: uint, end-block: uint, active: bool })

(define-map rack-leases { rack-id: uint } { lease-id: uint })

(define-map tenant-balance { tenant: principal } { balance: uint })

(define-public (register-rack (location (string-ascii 64)) (power uint) (cooling uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (let ((new-rack-id (+ (var-get total-racks) u1)))
      (map-set racks { rack-id: new-rack-id } { location: location, power-capacity: power, cooling-capacity: cooling, available: true })
      (var-set total-racks new-rack-id)
      (ok new-rack-id)
    )
  )
)

(define-public (lease-rack (rack-id uint) (monthly-price uint) (duration-blocks uint))
  (begin
    (let ((rack (map-get? racks { rack-id: rack-id })))
      (asserts! (is-some rack) (err ERR-NOT-FOUND))
      (asserts! (get available (unwrap! rack (err ERR-NOT-FOUND))) (err ERR-ALREADY-LEASED))
      (let ((new-lease-id (+ (var-get lease-counter) u1)))
        (map-set leases { lease-id: new-lease-id } { tenant: tx-sender, rack-id: rack-id, monthly-price: monthly-price, start-block: burn-block-height, end-block: (+ burn-block-height duration-blocks), active: true })
        (map-set rack-leases { rack-id: rack-id } { lease-id: new-lease-id })
        (map-set racks { rack-id: rack-id } { location: (get location (unwrap! rack (err ERR-NOT-FOUND))), power-capacity: (get power-capacity (unwrap! rack (err ERR-NOT-FOUND))), cooling-capacity: (get cooling-capacity (unwrap! rack (err ERR-NOT-FOUND))), available: false })
        (var-set lease-counter new-lease-id)
        (ok new-lease-id)
      )
    )
  )
)

(define-public (terminate-lease (lease-id uint))
  (begin
    (let ((lease (map-get? leases { lease-id: lease-id })))
      (asserts! (is-some lease) (err ERR-NOT-FOUND))
      (let ((lease-data (unwrap! lease (err ERR-NOT-FOUND))))
        (asserts! (is-eq tx-sender (get tenant lease-data)) (err ERR-UNAUTHORIZED))
        (asserts! (get active lease-data) (err ERR-INVALID-LEASE))
        (map-set leases { lease-id: lease-id } { tenant: (get tenant lease-data), rack-id: (get rack-id lease-data), monthly-price: (get monthly-price lease-data), start-block: (get start-block lease-data), end-block: (get end-block lease-data), active: false })
        (map-set racks { rack-id: (get rack-id lease-data) } { location: (get location (unwrap! (map-get? racks { rack-id: (get rack-id lease-data) }) (err ERR-NOT-FOUND))), power-capacity: (get power-capacity (unwrap! (map-get? racks { rack-id: (get rack-id lease-data) }) (err ERR-NOT-FOUND))), cooling-capacity: (get cooling-capacity (unwrap! (map-get? racks { rack-id: (get rack-id lease-data) }) (err ERR-NOT-FOUND))), available: true })
        (ok true)
      )
    )
  )
)

(define-public (deposit-balance (amount uint))
  (begin
    (let ((current (default-to u0 (get balance (map-get? tenant-balance { tenant: tx-sender })))))
      (map-set tenant-balance { tenant: tx-sender } { balance: (+ current amount) })
      (ok (+ current amount))
    )
  )
)

(define-read-only (get-rack-info (rack-id uint))
  (map-get? racks { rack-id: rack-id })
)

(define-read-only (get-lease-info (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-tenant-balance (tenant principal))
  (default-to u0 (get balance (map-get? tenant-balance { tenant: tenant })))
)
