(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_BLOOD_BANK_EXISTS (err u101))
(define-constant ERR_BLOOD_BANK_NOT_FOUND (err u102))
(define-constant ERR_DONOR_NOT_FOUND (err u103))
(define-constant ERR_INSUFFICIENT_BLOOD (err u104))
(define-constant ERR_INVALID_BLOOD_TYPE (err u105))
(define-constant ERR_BADGE_NOT_FOUND (err u106))
(define-constant ERR_ALREADY_OWNS_BADGE (err u107))

(define-constant WHOLE_BLOOD_SHELF_LIFE u6048)
(define-constant PLATELET_SHELF_LIFE u720)
(define-constant PLASMA_SHELF_LIFE u17280)
(define-constant ERR_BATCH_NOT_FOUND (err u114))
(define-constant ERR_EXPIRED_BLOOD (err u115))

(define-data-var next-batch-id uint u1)

(define-constant ERR_INVALID_URGENCY_LEVEL (err u108))
(define-constant ERR_URGENCY_NOT_FOUND (err u109))

(define-constant REPUTATION_PER_DONATION u10)
(define-constant REFERRAL_BONUS u50)
(define-constant CONSISTENCY_BONUS_THRESHOLD u144)
(define-constant CONSISTENCY_BONUS u25)
(define-constant ERR_ALREADY_REFERRED (err u116))
(define-constant ERR_CANNOT_SELF_REFER (err u117))

(define-non-fungible-token donor-badge uint)

(define-data-var next-badge-id uint u1)
(define-data-var next-blood-bank-id uint u1)

(define-constant ERR_REQUEST_NOT_FOUND (err u110))
(define-constant ERR_REQUEST_EXPIRED (err u111))
(define-constant ERR_REQUEST_ALREADY_FULFILLED (err u112))
(define-constant ERR_INVALID_EXPIRATION (err u113))

(define-data-var next-request-id uint u1)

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

(define-map emergency-requests
  uint
  {
    requesting-bank: uint,
    blood-type: (string-ascii 3),
    units-needed: uint,
    urgency-level: uint,
    reason: (string-ascii 150),
    expires-at: uint,
    created-at: uint,
    fulfilled: bool,
    fulfilled-by: (optional uint),
    fulfilled-at: (optional uint)
  }
)

(define-map request-responses
  {request-id: uint, responding-bank: uint}
  {
    units-offered: uint,
    response-time: uint,
    accepted: bool
  }
)

(define-read-only (get-emergency-request (request-id uint))
  (map-get? emergency-requests request-id)
)

(define-read-only (get-request-response (request-id uint) (responding-bank uint))
  (map-get? request-responses {request-id: request-id, responding-bank: responding-bank})
)

(define-read-only (is-request-active (request-id uint))
  (match (map-get? emergency-requests request-id)
    request-info (and 
      (not (get fulfilled request-info))
      (> (get expires-at request-info) stacks-block-height)
    )
    false
  )
)

(define-public (create-emergency-request (blood-type (string-ascii 3)) (units-needed uint) (urgency-level uint) (reason (string-ascii 150)) (duration-blocks uint))
  (let (
    (request-id (var-get next-request-id))
    (bank-info (unwrap! (map-get? blood-banks request-id) ERR_BLOOD_BANK_NOT_FOUND))
    (expires-at (+ stacks-block-height duration-blocks))
  )
    (asserts! (> duration-blocks u0) ERR_INVALID_EXPIRATION)
    (asserts! (and (>= urgency-level u1) (<= urgency-level u5)) ERR_INVALID_URGENCY_LEVEL)
    (map-set emergency-requests request-id {
      requesting-bank: request-id,
      blood-type: blood-type,
      units-needed: units-needed,
      urgency-level: urgency-level,
      reason: reason,
      expires-at: expires-at,
      created-at: stacks-block-height,
      fulfilled: false,
      fulfilled-by: none,
      fulfilled-at: none
    })
    (var-set next-request-id (+ request-id u1))
    (ok request-id)
  )
)

(define-public (respond-to-emergency (request-id uint) (units-offered uint))
  (let (
    (request-info (unwrap! (map-get? emergency-requests request-id) ERR_REQUEST_NOT_FOUND))
    (bank-info (unwrap! (map-get? blood-banks request-id) ERR_BLOOD_BANK_NOT_FOUND))
  )
    (asserts! (is-request-active request-id) ERR_REQUEST_EXPIRED)
    (asserts! (is-eq tx-sender (get owner bank-info)) ERR_NOT_AUTHORIZED)
    (map-set request-responses 
      {request-id: request-id, responding-bank: request-id}
      {
        units-offered: units-offered,
        response-time: stacks-block-height,
        accepted: false
      }
    )
    (ok true)
  )
)


(define-map blood-batches
  uint
  {
    bank-id: uint,
    blood-type: (string-ascii 3),
    component-type: (string-ascii 10),
    units: uint,
    donated-at: uint,
    expires-at: uint,
    expired: bool
  }
)

(define-map bank-batches
  {bank-id: uint, blood-type: (string-ascii 3)}
  (list 50 uint)
)

(define-read-only (get-blood-batch (batch-id uint))
  (map-get? blood-batches batch-id)
)

(define-read-only (get-fresh-inventory (bank-id uint) (blood-type (string-ascii 3)))
  (let ((current-height stacks-block-height))
    (fold check-fresh-batch
      (default-to (list) (map-get? bank-batches {bank-id: bank-id, blood-type: blood-type}))
      {total-units: u0, current-height: current-height}
    )
  )
)

(define-read-only (is-batch-expired (batch-id uint))
  (match (map-get? blood-batches batch-id)
    batch-info (or 
      (get expired batch-info)
      (>= stacks-block-height (get expires-at batch-info))
    )
    true
  )
)

(define-public (create-blood-batch (bank-id uint) (blood-type (string-ascii 3)) (component-type (string-ascii 10)) (units uint))
  (let (
    (batch-id (var-get next-batch-id))
    (shelf-life (get-shelf-life component-type))
    (expires-at (+ stacks-block-height shelf-life))
    (existing-batches (default-to (list) (map-get? bank-batches {bank-id: bank-id, blood-type: blood-type})))
  )
    (map-set blood-batches batch-id {
      bank-id: bank-id,
      blood-type: blood-type,
      component-type: component-type,
      units: units,
      donated-at: stacks-block-height,
      expires-at: expires-at,
      expired: false
    })
    (map-set bank-batches 
      {bank-id: bank-id, blood-type: blood-type}
      (unwrap! (as-max-len? (append existing-batches batch-id) u50) (err u500))
    )
    (var-set next-batch-id (+ batch-id u1))
    (ok batch-id)
  )
)

(define-public (mark-expired-batches (bank-id uint) (blood-type (string-ascii 3)))
  (let ((current-height stacks-block-height))
    (ok (fold mark-batch-if-expired
      (default-to (list) (map-get? bank-batches {bank-id: bank-id, blood-type: blood-type}))
      u0
    ))
  )
)


(define-private (get-shelf-life (component-type (string-ascii 10)))
  (if (is-eq component-type "whole")
    WHOLE_BLOOD_SHELF_LIFE
    (if (is-eq component-type "platelets")
      PLATELET_SHELF_LIFE
      PLASMA_SHELF_LIFE
    )
  )
)

(define-private (check-fresh-batch (batch-id uint) (acc {total-units: uint, current-height: uint}))
  (match (map-get? blood-batches batch-id)
    batch-info (if (and 
      (not (get expired batch-info))
      (< (get current-height acc) (get expires-at batch-info))
    )
      {total-units: (+ (get total-units acc) (get units batch-info)), current-height: (get current-height acc)}
      acc
    )
    acc
  )
)

(define-private (mark-batch-if-expired (batch-id uint) (acc uint))
  (match (map-get? blood-batches batch-id)
    batch-info (if (>= stacks-block-height (get expires-at batch-info))
      (begin 
        (map-set blood-batches batch-id (merge batch-info {expired: true}))
        (+ acc u1)
      )
      acc
    )
    acc
  )
)


(define-map blood-compatibility
  (string-ascii 3)
  (list 8 (string-ascii 3))
)

(define-constant EMPTY_STRING_LIST (list))

(define-read-only (get-compatible-blood-types (blood-type (string-ascii 3)))
  (default-to EMPTY_STRING_LIST (map-get? blood-compatibility blood-type))
)

(define-read-only (is-blood-type-compatible (needed (string-ascii 3)) (available (string-ascii 3)))
  (or
    (is-eq needed available)
    (is-some (index-of? (get-compatible-blood-types needed) available))
  )
)

(define-read-only (get-compatible-inventory (bank-id uint) (needed-blood-type (string-ascii 3)))
  (let (
    (compatible-types (get-compatible-blood-types needed-blood-type))
    (exact-match (map-get? blood-inventory {bank-id: bank-id, blood-type: needed-blood-type}))
  )
    {
      exact-match: exact-match,
      compatible-available: (check-compatible-types bank-id compatible-types)
    }
  )
)

(define-private (check-compatible-types (bank-id uint) (blood-types (list 8 (string-ascii 3))))
  (fold accumulate-compatible-inventory blood-types {bank-id: bank-id, results: (list)})
)

(define-private (accumulate-compatible-inventory (blood-type (string-ascii 3)) (acc {bank-id: uint, results: (list 10 {blood-type: (string-ascii 3), units: uint})}))
  (let (
    (inventory-data (map-get? blood-inventory {bank-id: (get bank-id acc), blood-type: blood-type}))
    (current-results (get results acc))
  )
    (match inventory-data
      found-inventory {
        bank-id: (get bank-id acc),
        results: (unwrap! 
          (as-max-len? 
            (append current-results {blood-type: blood-type, units: (get units found-inventory)}) 
            u10
          ) 
          acc
        )
      }
      acc
    )
  )
)

(define-public (initialize-blood-compatibility)
  (begin
    (map-set blood-compatibility "A+" (list "A+" "A-" "O+" "O-"))
    (map-set blood-compatibility "A-" (list "A-" "O-"))
    (map-set blood-compatibility "B+" (list "B+" "B-" "O+" "O-"))
    (map-set blood-compatibility "B-" (list "B-" "O-"))
    (map-set blood-compatibility "AB+" (list "AB+" "AB-" "A+" "A-" "B+" "B-" "O+" "O-"))
    (map-set blood-compatibility "AB-" (list "AB-" "A-" "B-" "O-"))
    (map-set blood-compatibility "O+" (list "O+" "O-"))
    (map-set blood-compatibility "O-" (list "O-"))
    (ok true)
  )
)


(define-map donor-reputation
  principal
  {
    reputation-score: uint,
    referrals-made: uint,
    referred-by: (optional principal),
    last-reputation-update: uint
  }
)

(define-map referral-chain
  principal
  (list 20 principal)
)

(define-read-only (get-donor-reputation (donor principal))
  (default-to 
    {reputation-score: u0, referrals-made: u0, referred-by: none, last-reputation-update: u0}
    (map-get? donor-reputation donor)
  )
)

(define-read-only (get-referral-chain (referrer principal))
  (default-to (list) (map-get? referral-chain referrer))
)

(define-read-only (calculate-current-reputation (donor principal))
  (let (
    (donor-info (unwrap! (map-get? donors donor) (ok u0)))
    (rep-info (get-donor-reputation donor))
    (base-rep (* (get total-donations donor-info) REPUTATION_PER_DONATION))
    (referral-bonus (* (get referrals-made rep-info) REFERRAL_BONUS))
  )
    (ok (+ (+ base-rep referral-bonus) (get reputation-score rep-info)))
  )
)

(define-public (register-donor-with-referral 
  (name (string-ascii 50)) 
  (blood-type (string-ascii 3)) 
  (referrer (optional principal)))
  (begin
    (asserts! (not (is-eq (some tx-sender) referrer)) ERR_CANNOT_SELF_REFER)
    (match referrer
      ref-principal 
        (begin
          (asserts! (is-some (map-get? donors ref-principal)) ERR_DONOR_NOT_FOUND)
          (let ((ref-rep (get-donor-reputation ref-principal)))
            (map-set donor-reputation ref-principal 
              (merge ref-rep {referrals-made: (+ (get referrals-made ref-rep) u1)})
            )
            (let ((existing-chain (get-referral-chain ref-principal)))
              (map-set referral-chain ref-principal
                (unwrap! (as-max-len? (append existing-chain tx-sender) u20) (err u500))
              )
            )
          )
        )
      true
    )
    (map-set donors tx-sender {
      name: name,
      blood-type: blood-type,
      total-donations: u0,
      last-donation: u0,
      registered: true
    })
    (map-set donor-donation-count tx-sender u0)
    (map-set donor-reputation tx-sender {
      reputation-score: u0,
      referrals-made: u0,
      referred-by: referrer,
      last-reputation-update: stacks-block-height
    })
    (ok true)
  )
)

(define-public (update-reputation-on-donation (donor principal))
  (let (
    (donor-info (unwrap! (map-get? donors donor) ERR_DONOR_NOT_FOUND))
    (rep-info (get-donor-reputation donor))
    (blocks-since-last (- stacks-block-height (get last-donation donor-info)))
    (consistency-bonus (if (< blocks-since-last CONSISTENCY_BONUS_THRESHOLD) CONSISTENCY_BONUS u0))
    (new-score (+ (+ (get reputation-score rep-info) REPUTATION_PER_DONATION) consistency-bonus))
  )
    (map-set donor-reputation donor
      (merge rep-info {
        reputation-score: new-score,
        last-reputation-update: stacks-block-height
      })
    )
    (ok new-score)
  )
)