;; rain-check-accumulation-ledger
;; Audits favors owed after inevitable cancellations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-fulfilled (err u202))
(define-constant err-invalid-priority (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-self-issue (err u205))
(define-constant err-max-debt (err u206))

;; Maximum priority level
(define-constant max-priority u5)

;; Maximum unfulfilled rain checks per pair
(define-constant max-debt-per-person u10)

;; Data Variables
(define-data-var rain-check-counter uint u0)

;; Data Maps

;; Store individual rain check records
(define-map rain-checks
    { rain-check-id: uint }
    {
        issuer: principal,
        recipient: principal,
        reason: (string-ascii 100),
        issue-date: uint,
        fulfilled: bool,
        fulfilled-date: (optional uint),
        priority: uint,
        notes: (string-ascii 200)
    }
)

;; Track total debt between two people
(define-map social-debt
    { issuer: principal, recipient: principal }
    {
        total-rain-checks: uint,
        unfulfilled-count: uint,
        last-issue-date: uint,
        priority-score: uint
    }
)

;; Track user's total social obligations
(define-map user-stats
    { user: principal }
    {
        total-issued: uint,
        total-received: uint,
        total-fulfilled: uint,
        total-unfulfilled: uint,
        reputation-score: uint
    }
)

;; Link rain checks to debt records
(define-map debt-rain-checks
    { issuer: principal, recipient: principal, rain-check-id: uint }
    { active: bool }
)

;; Read-only functions

;; Get rain check details
(define-read-only (get-rain-check (rain-check-id uint))
    (ok (map-get? rain-checks { rain-check-id: rain-check-id }))
)

;; Get debt between two people
(define-read-only (get-social-debt (issuer principal) (recipient principal))
    (ok (map-get? social-debt { issuer: issuer, recipient: recipient }))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
    (ok (map-get? user-stats { user: user }))
)

;; Get total unfulfilled rain checks for a user
(define-read-only (get-total-unfulfilled (user principal))
    (match (map-get? user-stats { user: user })
        stats (ok (get total-unfulfilled stats))
        (ok u0)
    )
)

;; Get reputation score for a user
(define-read-only (get-reputation (user principal))
    (match (map-get? user-stats { user: user })
        stats (ok (get reputation-score stats))
        (ok u100) ;; Default perfect score
    )
)

;; Check if a specific rain check is fulfilled
(define-read-only (is-fulfilled (rain-check-id uint))
    (match (map-get? rain-checks { rain-check-id: rain-check-id })
        rain-check (ok (get fulfilled rain-check))
        (ok false)
    )
)

;; Get debt count between two people
(define-read-only (get-debt-count (issuer principal) (recipient principal))
    (match (map-get? social-debt { issuer: issuer, recipient: recipient })
        debt (ok (get unfulfilled-count debt))
        (ok u0)
    )
)

;; Calculate priority based on unfulfilled count
(define-read-only (calculate-priority (unfulfilled-count uint))
    (if (<= unfulfilled-count u2)
        (ok u1)
        (if (<= unfulfilled-count u4)
            (ok u2)
            (if (<= unfulfilled-count u6)
                (ok u3)
                (if (<= unfulfilled-count u8)
                    (ok u4)
                    (ok u5)
                )
            )
        )
    )
)

;; Public functions

;; Issue a new rain check
(define-public (issue-rain-check (recipient principal) (reason (string-ascii 100)) (notes (string-ascii 200)))
    (let
        (
            (issuer tx-sender)
            (rain-check-id (+ (var-get rain-check-counter) u1))
            (current-debt (default-to 
                { total-rain-checks: u0, unfulfilled-count: u0, last-issue-date: u0, priority-score: u1 }
                (map-get? social-debt { issuer: issuer, recipient: recipient })
            ))
            (issuer-stats (default-to
                { total-issued: u0, total-received: u0, total-fulfilled: u0, total-unfulfilled: u0, reputation-score: u100 }
                (map-get? user-stats { user: issuer })
            ))
            (recipient-stats (default-to
                { total-issued: u0, total-received: u0, total-fulfilled: u0, total-unfulfilled: u0, reputation-score: u100 }
                (map-get? user-stats { user: recipient })
            ))
            (new-unfulfilled (+ (get unfulfilled-count current-debt) u1))
            (new-priority (unwrap! (calculate-priority new-unfulfilled) err-invalid-priority))
        )
        (asserts! (not (is-eq issuer recipient)) err-self-issue)
        (asserts! (< (get unfulfilled-count current-debt) max-debt-per-person) err-max-debt)
        
        ;; Store the rain check
        (map-set rain-checks
            { rain-check-id: rain-check-id }
            {
                issuer: issuer,
                recipient: recipient,
                reason: reason,
                issue-date: stacks-block-height,
                fulfilled: false,
                fulfilled-date: none,
                priority: new-priority,
                notes: notes
            }
        )
        
        ;; Link rain check to debt record
        (map-set debt-rain-checks
            { issuer: issuer, recipient: recipient, rain-check-id: rain-check-id }
            { active: true }
        )
        
        ;; Update social debt
        (map-set social-debt
            { issuer: issuer, recipient: recipient }
            {
                total-rain-checks: (+ (get total-rain-checks current-debt) u1),
                unfulfilled-count: new-unfulfilled,
                last-issue-date: stacks-block-height,
                priority-score: new-priority
            }
        )
        
        ;; Update issuer stats
        (map-set user-stats
            { user: issuer }
            {
                total-issued: (+ (get total-issued issuer-stats) u1),
                total-received: (get total-received issuer-stats),
                total-fulfilled: (get total-fulfilled issuer-stats),
                total-unfulfilled: (+ (get total-unfulfilled issuer-stats) u1),
                reputation-score: (if (> (get reputation-score issuer-stats) u5)
                    (- (get reputation-score issuer-stats) u5)
                    u0
                )
            }
        )
        
        ;; Update recipient stats
        (map-set user-stats
            { user: recipient }
            {
                total-issued: (get total-issued recipient-stats),
                total-received: (+ (get total-received recipient-stats) u1),
                total-fulfilled: (get total-fulfilled recipient-stats),
                total-unfulfilled: (get total-unfulfilled recipient-stats),
                reputation-score: (get reputation-score recipient-stats)
            }
        )
        
        (var-set rain-check-counter rain-check-id)
        (ok rain-check-id)
    )
)

;; Mark a rain check as fulfilled
(define-public (fulfill-rain-check (rain-check-id uint))
    (let
        (
            (rain-check (unwrap! (map-get? rain-checks { rain-check-id: rain-check-id }) err-not-found))
            (issuer (get issuer rain-check))
            (recipient (get recipient rain-check))
            (current-debt (unwrap! (map-get? social-debt { issuer: issuer, recipient: recipient }) err-not-found))
            (issuer-stats (unwrap! (map-get? user-stats { user: issuer }) err-not-found))
        )
        (asserts! (is-eq tx-sender issuer) err-unauthorized)
        (asserts! (not (get fulfilled rain-check)) err-already-fulfilled)
        
        ;; Update rain check
        (map-set rain-checks
            { rain-check-id: rain-check-id }
            (merge rain-check {
                fulfilled: true,
                fulfilled-date: (some stacks-block-height)
            })
        )
        
        ;; Update social debt
        (let
            (
                (new-unfulfilled (if (> (get unfulfilled-count current-debt) u0)
                    (- (get unfulfilled-count current-debt) u1)
                    u0
                ))
                (new-priority (unwrap! (calculate-priority new-unfulfilled) err-invalid-priority))
            )
            (map-set social-debt
                { issuer: issuer, recipient: recipient }
                (merge current-debt {
                    unfulfilled-count: new-unfulfilled,
                    priority-score: new-priority
                })
            )
        )
        
        ;; Update issuer stats and improve reputation
        (map-set user-stats
            { user: issuer }
            {
                total-issued: (get total-issued issuer-stats),
                total-received: (get total-received issuer-stats),
                total-fulfilled: (+ (get total-fulfilled issuer-stats) u1),
                total-unfulfilled: (if (> (get total-unfulfilled issuer-stats) u0)
                    (- (get total-unfulfilled issuer-stats) u1)
                    u0
                ),
                reputation-score: (if (< (get reputation-score issuer-stats) u95)
                    (+ (get reputation-score issuer-stats) u5)
                    u100
                )
            }
        )
        
        (ok true)
    )
)

;; Forgive a rain check (recipient only)
(define-public (forgive-rain-check (rain-check-id uint))
    (let
        (
            (rain-check (unwrap! (map-get? rain-checks { rain-check-id: rain-check-id }) err-not-found))
            (issuer (get issuer rain-check))
            (recipient (get recipient rain-check))
        )
        (asserts! (is-eq tx-sender recipient) err-unauthorized)
        (asserts! (not (get fulfilled rain-check)) err-already-fulfilled)
        
        ;; Mark as fulfilled (forgiven)
        (map-set rain-checks
            { rain-check-id: rain-check-id }
            (merge rain-check {
                fulfilled: true,
                fulfilled-date: (some stacks-block-height)
            })
        )
        
        (ok true)
    )
)

;; Private helper functions
(define-private (init-default-stats)
    (begin
        ;; Initialize contract owner stats
        (map-set user-stats
            { user: contract-owner }
            {
                total-issued: u0,
                total-received: u0,
                total-fulfilled: u0,
                total-unfulfilled: u0,
                reputation-score: u100
            }
        )
        true
    )
)

;; Initialize on deployment
(init-default-stats)

