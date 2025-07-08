(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_BLOOD_BANK_EXISTS (err u101))
(define-constant ERR_BLOOD_BANK_NOT_FOUND (err u102))
(define-constant ERR_DONOR_NOT_FOUND (err u103))
(define-constant ERR_INSUFFICIENT_BLOOD (err u104))
(define-constant ERR_INVALID_BLOOD_TYPE (err u105))
(define-constant ERR_BADGE_NOT_FOUND (err u106))
(define-constant ERR_ALREADY_OWNS_BADGE (err u107))

(define-constant ERR_INVALID_URGENCY_LEVEL (err u108))
(define-constant ERR_URGENCY_NOT_FOUND (err u109))

(define-non-fungible-token donor-badge uint)

(define-data-var next-badge-id uint u1)
(define-data-var next-blood-bank-id uint u1)

(define-map blood-banks
  uint
  {
    name: (string-ascii 50),
    location: (string-ascii 100),
    owner: principal,
    active: bool
  }
)

(define-map blood-inventory
  {bank-id: uint, blood-type: (string-ascii 3)}
  {
    units: uint,
    last-updated: uint
  }
)

(define-map donors
  principal
  {
    name: (string-ascii 50),
    blood-type: (string-ascii 3),
    total-donations: uint,
    last-donation: uint,
    registered: bool
  }
)

(define-map donations
  {donor: principal, donation-id: uint}
  {
    bank-id: uint,
    blood-type: (string-ascii 3),
    units: uint,
    timestamp: uint
  }
)

(define-map donor-donation-count principal uint)

(define-map badge-metadata
  uint
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    image-uri: (string-ascii 200),
    required-donations: uint
  }
)

(define-map donor-badges
  {donor: principal, badge-id: uint}
  bool
)

(define-read-only (get-blood-bank (bank-id uint))
  (map-get? blood-banks bank-id)
)

(define-read-only (get-blood-inventory (bank-id uint) (blood-type (string-ascii 3)))
  (map-get? blood-inventory {bank-id: bank-id, blood-type: blood-type})
)

(define-read-only (get-donor (donor principal))
  (map-get? donors donor)
)

(define-read-only (get-donation (donor principal) (donation-id uint))
  (map-get? donations {donor: donor, donation-id: donation-id})
)

(define-read-only (get-badge-metadata (badge-id uint))
  (map-get? badge-metadata badge-id)
)

(define-read-only (has-badge (donor principal) (badge-id uint))
  (default-to false (map-get? donor-badges {donor: donor, badge-id: badge-id}))
)

(define-read-only (get-donor-donation-count (donor principal))
  (default-to u0 (map-get? donor-donation-count donor))
)

(define-public (register-blood-bank (name (string-ascii 50)) (location (string-ascii 100)))
  (let ((bank-id (var-get next-blood-bank-id)))
    (map-set blood-banks bank-id {
      name: name,
      location: location,
      owner: tx-sender,
      active: true
    })
    (var-set next-blood-bank-id (+ bank-id u1))
    (ok bank-id)
  )
)

(define-public (register-donor (name (string-ascii 50)) (blood-type (string-ascii 3)))
  (begin
    (map-set donors tx-sender {
      name: name,
      blood-type: blood-type,
      total-donations: u0,
      last-donation: u0,
      registered: true
    })
    (map-set donor-donation-count tx-sender u0)
    (ok true)
  )
)

(define-public (create-badge (name (string-ascii 50)) (description (string-ascii 200)) (image-uri (string-ascii 200)) (required-donations uint))
  (let ((badge-id (var-get next-badge-id)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set badge-metadata badge-id {
      name: name,
      description: description,
      image-uri: image-uri,
      required-donations: required-donations
    })
    (var-set next-badge-id (+ badge-id u1))
    (ok badge-id)
  )
)

(define-public (donate-blood (bank-id uint) (blood-type (string-ascii 3)) (units uint))
  (let (
    (donor-info (unwrap! (map-get? donors tx-sender) ERR_DONOR_NOT_FOUND))
    (bank-info (unwrap! (map-get? blood-banks bank-id) ERR_BLOOD_BANK_NOT_FOUND))
    (current-donation-count (get-donor-donation-count tx-sender))
    (new-donation-count (+ current-donation-count u1))
    (current-inventory (default-to {units: u0, last-updated: u0} 
                       (map-get? blood-inventory {bank-id: bank-id, blood-type: blood-type})))
  )
    (asserts! (get active bank-info) ERR_BLOOD_BANK_NOT_FOUND)
    (map-set blood-inventory 
      {bank-id: bank-id, blood-type: blood-type}
      {
        units: (+ (get units current-inventory) units),
        last-updated: stacks-block-height
      }
    )
    (map-set donors tx-sender 
      (merge donor-info {
        total-donations: (+ (get total-donations donor-info) units),
        last-donation: stacks-block-height
      })
    )
    (map-set donations 
      {donor: tx-sender, donation-id: new-donation-count}
      {
        bank-id: bank-id,
        blood-type: blood-type,
        units: units,
        timestamp: stacks-block-height
      }
    )
    (map-set donor-donation-count tx-sender new-donation-count)
    (try! (check-and-award-badges tx-sender new-donation-count))
    (ok true)
  )
)

(define-public (use-blood (bank-id uint) (blood-type (string-ascii 3)) (units uint))
  (let (
    (bank-info (unwrap! (map-get? blood-banks bank-id) ERR_BLOOD_BANK_NOT_FOUND))
    (current-inventory (unwrap! (map-get? blood-inventory {bank-id: bank-id, blood-type: blood-type}) ERR_BLOOD_BANK_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get owner bank-info)) ERR_NOT_AUTHORIZED)
    (asserts! (>= (get units current-inventory) units) ERR_INSUFFICIENT_BLOOD)
    (map-set blood-inventory 
      {bank-id: bank-id, blood-type: blood-type}
      {
        units: (- (get units current-inventory) units),
        last-updated: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-private (check-and-award-badges (donor principal) (donation-count uint))
  (begin
    (try! (if (and (>= donation-count u5) (not (has-badge donor u1)))
      (award-badge donor u1)
      (ok true)
    ))
    (try! (if (and (>= donation-count u10) (not (has-badge donor u2)))
      (award-badge donor u2)
      (ok true)
    ))
    (try! (if (and (>= donation-count u25) (not (has-badge donor u3)))
      (award-badge donor u3)
      (ok true)
    ))
    (ok true)
  )
)

(define-private (award-badge (donor principal) (badge-id uint))
  (let ((badge-info (unwrap! (map-get? badge-metadata badge-id) ERR_BADGE_NOT_FOUND)))
    (asserts! (not (has-badge donor badge-id)) ERR_ALREADY_OWNS_BADGE)
    (try! (nft-mint? donor-badge badge-id donor))
    (map-set donor-badges {donor: donor, badge-id: badge-id} true)
    (ok true)
  )
)

(define-public (initialize-default-badges)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (try! (create-badge "Bronze Donor" "Awarded for 5 blood donations" "https://example.com/bronze.png" u5))
    (try! (create-badge "Silver Donor" "Awarded for 10 blood donations" "https://example.com/silver.png" u10))
    (try! (create-badge "Gold Donor" "Awarded for 25 blood donations" "https://example.com/gold.png" u25))
    (ok true)
  )
)

(define-public (deactivate-blood-bank (bank-id uint))
  (let ((bank-info (unwrap! (map-get? blood-banks bank-id) ERR_BLOOD_BANK_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get owner bank-info)) ERR_NOT_AUTHORIZED)
    (map-set blood-banks bank-id (merge bank-info {active: false}))
    (ok true)
  )
)

(define-public (activate-blood-bank (bank-id uint))
  (let ((bank-info (unwrap! (map-get? blood-banks bank-id) ERR_BLOOD_BANK_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get owner bank-info)) ERR_NOT_AUTHORIZED)
    (map-set blood-banks bank-id (merge bank-info {active: true}))
    (ok true)
  )
)


(define-map blood-urgency
  {bank-id: uint, blood-type: (string-ascii 3)}
  {
    urgency-level: uint,
    reason: (string-ascii 100),
    set-at: uint,
    expires-at: uint
  }
)

(define-read-only (get-blood-urgency (bank-id uint) (blood-type (string-ascii 3)))
  (map-get? blood-urgency {bank-id: bank-id, blood-type: blood-type})
)

(define-read-only (is-blood-urgent (bank-id uint) (blood-type (string-ascii 3)))
  (match (map-get? blood-urgency {bank-id: bank-id, blood-type: blood-type})
    urgency-info (and 
      (> (get urgency-level urgency-info) u0)
      (> (get expires-at urgency-info) stacks-block-height)
    )
    false
  )
)

(define-read-only (get-most-urgent-blood-types)
  (let (
    (current-height stacks-block-height)
  )
    (ok "Query urgent blood types across all active banks")
  )
)

(define-public (set-blood-urgency (bank-id uint) (blood-type (string-ascii 3)) (urgency-level uint) (reason (string-ascii 100)) (duration-blocks uint))
  (let (
    (bank-info (unwrap! (map-get? blood-banks bank-id) ERR_BLOOD_BANK_NOT_FOUND))
    (expires-at (+ stacks-block-height duration-blocks))
  )
    (asserts! (is-eq tx-sender (get owner bank-info)) ERR_NOT_AUTHORIZED)
    (asserts! (get active bank-info) ERR_BLOOD_BANK_NOT_FOUND)
    (asserts! (and (>= urgency-level u1) (<= urgency-level u5)) ERR_INVALID_URGENCY_LEVEL)
    (map-set blood-urgency
      {bank-id: bank-id, blood-type: blood-type}
      {
        urgency-level: urgency-level,
        reason: reason,
        set-at: stacks-block-height,
        expires-at: expires-at
      }
    )
    (ok true)
  )
)

(define-public (remove-blood-urgency (bank-id uint) (blood-type (string-ascii 3)))
  (let (
    (bank-info (unwrap! (map-get? blood-banks bank-id) ERR_BLOOD_BANK_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get owner bank-info)) ERR_NOT_AUTHORIZED)
    (asserts! (is-some (map-get? blood-urgency {bank-id: bank-id, blood-type: blood-type})) ERR_URGENCY_NOT_FOUND)
    (map-delete blood-urgency {bank-id: bank-id, blood-type: blood-type})
    (ok true)
  )
)
