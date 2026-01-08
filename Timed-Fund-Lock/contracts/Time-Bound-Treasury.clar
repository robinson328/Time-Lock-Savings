;; Collaborative Savings & Time-Lock Protocol
;; description: A decentralized savings protocol enabling users to time-lock funds with flexible unlock conditions, create collaborative savings pools with multi-member contribution tracking, and process urgent withdrawal requests through community-governed voting mechanisms.
;; code by Airstarr

;; Error constants
(define-constant ERR-LOCK-NOT-FOUND (err u1001))
(define-constant ERR-UNLOCK-HEIGHT-NOT-REACHED (err u1002))
(define-constant ERR-INVALID-AMOUNT (err u1003))
(define-constant ERR-INVALID-UNLOCK-HEIGHT (err u1004))
(define-constant ERR-INVALID-LOCK-ID (err u1005))
(define-constant ERR-POOL-NOT-FOUND (err u2001))
(define-constant ERR-NOT-POOL-MEMBER (err u2002))
(define-constant ERR-POOL-ALREADY-COMPLETED (err u2003))
(define-constant ERR-EMPTY-POOL-NAME (err u2004))
(define-constant ERR-EMPTY-PARTICIPANT-LIST (err u2005))
(define-constant ERR-INVALID-TARGET-AMOUNT (err u2006))
(define-constant ERR-INVALID-POOL-ID (err u2007))
(define-constant ERR-TARGET-NOT-REACHED (err u4002))
(define-constant ERR-REQUEST-NOT-FOUND (err u5001))
(define-constant ERR-EMPTY-WITHDRAWAL-REASON (err u5002))
(define-constant ERR-INVALID-EVIDENCE-URL (err u5003))

;; Validation constants
(define-constant MIN-AMOUNT u1)
(define-constant MIN-NAME-LENGTH u1)
(define-constant MIN-REASON-LENGTH u1)
(define-constant MAX-URL-LENGTH u200)

;; Data storage counters
(define-data-var last-issued-lock-id uint u0)
(define-data-var last-issued-pool-id uint u0)
(define-data-var last-issued-request-id uint u0)

;; Map for user time-locked fund records
(define-map user-time-locked-funds
  {
    account-owner: principal,
    time-lock-id: uint
  }
  {
    locked-amount: uint,
    unlock-height: uint,
    allows-partial-withdrawal: bool
  }
)

;; Map for collaborative savings pool records
(define-map collaborative-savings-pools
  {
    pool-id: uint
  }
  {
    pool-name: (string-utf8 50),
    participant-list: (list 10 principal),
    target-amount: uint,
    accumulated-amount: uint,
    has-reached-goal: bool
  }
)

;; Map for urgent withdrawal request records
(define-map urgent-withdrawal-requests
  {
    withdrawal-request-id: uint
  }
  {
    requesting-user: principal,
    requested-amount: uint,
    withdrawal-reason: (string-utf8 200),
    supporting-evidence-url: (optional (string-utf8 200)),
    approval-vote-count: uint,
    total-vote-count: uint,
    withdrawal-approved: bool
  }
)

;; Read-only function to retrieve time-lock details
(define-read-only (get-time-lock-details (account-owner principal) (time-lock-id uint))
  (map-get? user-time-locked-funds { account-owner: account-owner, time-lock-id: time-lock-id })
)

;; Read-only function to retrieve savings pool details
(define-read-only (get-savings-pool-details (pool-id uint))
  (map-get? collaborative-savings-pools { pool-id: pool-id })
)

;; Read-only function to retrieve withdrawal request details
(define-read-only (get-withdrawal-request-details (withdrawal-request-id uint))
  (map-get? urgent-withdrawal-requests { withdrawal-request-id: withdrawal-request-id })
)

;; Public function to create a new time-locked fund
(define-public (create-time-locked-fund (locked-amount uint) (unlock-height uint) (allows-partial-withdrawal bool))
  (let
    (
      (current-lock-id (var-get last-issued-lock-id))
      (account-owner tx-sender)
      (validated-amount locked-amount)
      (validated-height unlock-height)
    )
    (asserts! (>= validated-amount MIN-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (> validated-height stacks-block-height) ERR-INVALID-UNLOCK-HEIGHT)
    (try! (stx-transfer? validated-amount account-owner (as-contract tx-sender)))
    (map-set user-time-locked-funds
      { account-owner: account-owner, time-lock-id: current-lock-id }
      {
        locked-amount: validated-amount,
        unlock-height: validated-height,
        allows-partial-withdrawal: allows-partial-withdrawal
      }
    )
    (var-set last-issued-lock-id (+ current-lock-id u1))
    (ok current-lock-id)
  )
)

;; Public function to release time-locked funds
(define-public (release-time-locked-funds (time-lock-id uint))
  (let
    (
      (account-owner tx-sender)
      (lock-record (unwrap! 
        (map-get? user-time-locked-funds { account-owner: account-owner, time-lock-id: time-lock-id })
        ERR-LOCK-NOT-FOUND
      ))
    )
    (asserts! (< time-lock-id (var-get last-issued-lock-id)) ERR-INVALID-LOCK-ID)
    (asserts! (>= stacks-block-height (get unlock-height lock-record)) ERR-UNLOCK-HEIGHT-NOT-REACHED)
    (if (get allows-partial-withdrawal lock-record)
      (ok true)
      (begin
        (try! (as-contract (stx-transfer? (get locked-amount lock-record) tx-sender account-owner)))
        (map-delete user-time-locked-funds { account-owner: account-owner, time-lock-id: time-lock-id })
        (ok true)
      )
    )
  )
)

;; Public function to initialize a collaborative savings pool
(define-public (initialize-savings-pool
  (pool-name (string-utf8 50))
  (participant-list (list 10 principal))
  (target-amount uint)
)
  (let
    (
      (current-pool-id (var-get last-issued-pool-id))
      (validated-name pool-name)
      (validated-participants participant-list)
      (validated-target target-amount)
    )
    (asserts! (>= (len validated-name) MIN-NAME-LENGTH) ERR-EMPTY-POOL-NAME)
    (asserts! (> (len validated-participants) u0) ERR-EMPTY-PARTICIPANT-LIST)
    (asserts! (>= validated-target MIN-AMOUNT) ERR-INVALID-TARGET-AMOUNT)
    (map-set collaborative-savings-pools
      { pool-id: current-pool-id }
      {
        pool-name: validated-name,
        participant-list: validated-participants,
        target-amount: validated-target,
        accumulated-amount: u0,
        has-reached-goal: false
      }
    )
    (var-set last-issued-pool-id (+ current-pool-id u1))
    (ok current-pool-id)
  )
)

;; Public function to add contribution to savings pool
(define-public (add-pool-contribution (pool-id uint) (contribution-amount uint))
  (let
    (
      (validated-contribution contribution-amount)
      (pool-record (unwrap!
        (map-get? collaborative-savings-pools { pool-id: pool-id })
        ERR-POOL-NOT-FOUND
      ))
      (contributor tx-sender)
    )
    (asserts! (< pool-id (var-get last-issued-pool-id)) ERR-INVALID-POOL-ID)
    (asserts! (>= validated-contribution MIN-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts!
      (is-some (index-of (get participant-list pool-record) contributor))
      ERR-NOT-POOL-MEMBER
    )
    (asserts! (not (get has-reached-goal pool-record)) ERR-POOL-ALREADY-COMPLETED)
    (try! (stx-transfer? validated-contribution contributor (as-contract tx-sender)))
    (map-set collaborative-savings-pools
      { pool-id: pool-id }
      (merge pool-record
        {
          accumulated-amount: (+ (get accumulated-amount pool-record) validated-contribution)
        }
      )
    )
    (ok true)
  )
)

;; Public function to mark savings pool goal as achieved
(define-public (mark-pool-goal-achieved (pool-id uint))
  (let
    (
      (pool-record (unwrap!
        (map-get? collaborative-savings-pools { pool-id: pool-id })
        ERR-POOL-NOT-FOUND
      ))
    )
    (asserts! (< pool-id (var-get last-issued-pool-id)) ERR-INVALID-POOL-ID)
    (asserts!
      (>= (get accumulated-amount pool-record) (get target-amount pool-record))
      ERR-TARGET-NOT-REACHED
    )
    (map-set collaborative-savings-pools
      { pool-id: pool-id }
      (merge pool-record { has-reached-goal: true })
    )
    (ok true)
  )
)

;; Public function to authorize pool withdrawal
(define-public (authorize-pool-withdrawal (pool-id uint))
  (let
    (
      (pool-record (unwrap!
        (map-get? collaborative-savings-pools { pool-id: pool-id })
        ERR-POOL-NOT-FOUND
      ))
    )
    (ok true)
  )
)

;; Public function to submit urgent withdrawal request
(define-public (submit-urgent-withdrawal-request
  (withdrawal-reason (string-utf8 200))
  (supporting-evidence-url (optional (string-utf8 200)))
)
  (let
    (
      (current-request-id (var-get last-issued-request-id))
      (requesting-user tx-sender)
      (validated-reason withdrawal-reason)
      (validated-url 
        (if (is-some supporting-evidence-url)
          (begin
            (asserts! (<= (len (unwrap-panic supporting-evidence-url)) MAX-URL-LENGTH) ERR-INVALID-EVIDENCE-URL)
            supporting-evidence-url
          )
          none
        )
      )
    )
    (asserts! (>= (len validated-reason) MIN-REASON-LENGTH) ERR-EMPTY-WITHDRAWAL-REASON)
    (map-set urgent-withdrawal-requests
      { withdrawal-request-id: current-request-id }
      {
        requesting-user: requesting-user,
        requested-amount: u0,
        withdrawal-reason: validated-reason,
        supporting-evidence-url: validated-url,
        approval-vote-count: u0,
        total-vote-count: u0,
        withdrawal-approved: false
      }
    )
    (var-set last-issued-request-id (+ current-request-id u1))
    (ok current-request-id)
  )
)

;; Public function to vote on urgent withdrawal approval
(define-public (vote-on-urgent-withdrawal (withdrawal-request-id uint))
  (let
    (
      (request-record (unwrap!
        (map-get? urgent-withdrawal-requests { withdrawal-request-id: withdrawal-request-id })
        ERR-REQUEST-NOT-FOUND
      ))
    )
    (ok true)
  )
)