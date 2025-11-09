;; relaxation-schedule-paradox-metric
;; Scores how busy your downtime is to prevent weekend overcommitment

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-weight (err u103))
(define-constant err-invalid-date (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-max-activities (err u106))

;; Default overcommitment threshold (points per day)
(define-constant default-threshold u20)

;; Maximum activities per day
(define-constant max-activities-per-day u15)

;; Data Variables
(define-data-var activity-counter uint u0)

;; Data Maps

;; Store weekend schedules by user and date
(define-map weekend-schedules
    { user: principal, date: uint }
    {
        total-score: uint,
        activity-count: uint,
        is-overcommitted: bool,
        threshold: uint
    }
)

;; Store individual activities
(define-map activities
    { activity-id: uint }
    {
        user: principal,
        date: uint,
        name: (string-ascii 50),
        weight: uint,
        category: (string-ascii 20),
        created-at: uint
    }
)

;; Store user-specific thresholds
(define-map user-thresholds
    { user: principal }
    { threshold: uint }
)

;; Store activity categories and their default weights
(define-map category-weights
    { category: (string-ascii 20) }
    { default-weight: uint }
)

;; Map activities to schedules
(define-map schedule-activities
    { user: principal, date: uint, activity-id: uint }
    { active: bool }
)

;; Read-only functions

;; Get weekend schedule for a user and date
(define-read-only (get-weekend-schedule (user principal) (date uint))
    (ok (map-get? weekend-schedules { user: user, date: date }))
)

;; Get activity details
(define-read-only (get-activity (activity-id uint))
    (ok (map-get? activities { activity-id: activity-id }))
)

;; Check if a user is overcommitted on a specific date
(define-read-only (is-overcommitted (user principal) (date uint))
    (match (map-get? weekend-schedules { user: user, date: date })
        schedule (ok (get is-overcommitted schedule))
        (ok false)
    )
)

;; Get user's custom threshold or default
(define-read-only (get-user-threshold (user principal))
    (match (map-get? user-thresholds { user: user })
        threshold-data (ok (get threshold threshold-data))
        (ok default-threshold)
    )
)

;; Get total score for a weekend
(define-read-only (get-weekend-score (user principal) (date uint))
    (match (map-get? weekend-schedules { user: user, date: date })
        schedule (ok (get total-score schedule))
        (ok u0)
    )
)

;; Get activity count for a date
(define-read-only (get-activity-count (user principal) (date uint))
    (match (map-get? weekend-schedules { user: user, date: date })
        schedule (ok (get activity-count schedule))
        (ok u0)
    )
)

;; Get category default weight
(define-read-only (get-category-weight (category (string-ascii 20)))
    (match (map-get? category-weights { category: category })
        weight-data (ok (get default-weight weight-data))
        (ok u5) ;; Default medium weight
    )
)

;; Calculate remaining capacity before overcommitment
(define-read-only (get-remaining-capacity (user principal) (date uint))
    (let
        (
            (threshold (unwrap! (get-user-threshold user) (ok u0)))
            (current-score (unwrap! (get-weekend-score user date) (ok u0)))
        )
        (if (>= current-score threshold)
            (ok u0)
            (ok (- threshold current-score))
        )
    )
)

;; Public functions

;; Initialize a weekend schedule
(define-public (create-weekend-schedule (date uint))
    (let
        (
            (user tx-sender)
            (threshold (unwrap-panic (get-user-threshold user)))
        )
        (asserts! (is-none (map-get? weekend-schedules { user: user, date: date })) err-already-exists)
        (asserts! (> date u0) err-invalid-date)
        (map-set weekend-schedules
            { user: user, date: date }
            {
                total-score: u0,
                activity-count: u0,
                is-overcommitted: false,
                threshold: threshold
            }
        )
        (ok true)
    )
)

;; Add an activity to a weekend schedule
(define-public (add-activity (date uint) (name (string-ascii 50)) (category (string-ascii 20)) (weight uint))
    (let
        (
            (user tx-sender)
            (activity-id (+ (var-get activity-counter) u1))
            (schedule (unwrap! (map-get? weekend-schedules { user: user, date: date }) err-not-found))
            (new-count (+ (get activity-count schedule) u1))
            (new-score (+ (get total-score schedule) weight))
            (threshold (get threshold schedule))
        )
        (asserts! (> weight u0) err-invalid-weight)
        (asserts! (<= weight u10) err-invalid-weight)
        (asserts! (< (get activity-count schedule) max-activities-per-day) err-max-activities)
        
        ;; Store the activity
        (map-set activities
            { activity-id: activity-id }
            {
                user: user,
                date: date,
                name: name,
                weight: weight,
                category: category,
                created-at: stacks-block-height
            }
        )
        
        ;; Link activity to schedule
        (map-set schedule-activities
            { user: user, date: date, activity-id: activity-id }
            { active: true }
        )
        
        ;; Update schedule
        (map-set weekend-schedules
            { user: user, date: date }
            {
                total-score: new-score,
                activity-count: new-count,
                is-overcommitted: (>= new-score threshold),
                threshold: threshold
            }
        )
        
        (var-set activity-counter activity-id)
        (ok activity-id)
    )
)

;; Remove an activity from schedule
(define-public (remove-activity (date uint) (activity-id uint))
    (let
        (
            (user tx-sender)
            (activity (unwrap! (map-get? activities { activity-id: activity-id }) err-not-found))
            (schedule (unwrap! (map-get? weekend-schedules { user: user, date: date }) err-not-found))
        )
        (asserts! (is-eq user (get user activity)) err-unauthorized)
        (asserts! (is-eq date (get date activity)) err-not-found)
        
        (let
            (
                (weight (get weight activity))
                (new-score (if (>= (get total-score schedule) weight)
                    (- (get total-score schedule) weight)
                    u0))
                (new-count (if (> (get activity-count schedule) u0)
                    (- (get activity-count schedule) u1)
                    u0))
                (threshold (get threshold schedule))
            )
            ;; Deactivate activity link
            (map-set schedule-activities
                { user: user, date: date, activity-id: activity-id }
                { active: false }
            )
            
            ;; Update schedule
            (map-set weekend-schedules
                { user: user, date: date }
                {
                    total-score: new-score,
                    activity-count: new-count,
                    is-overcommitted: (>= new-score threshold),
                    threshold: threshold
                }
            )
            (ok true)
        )
    )
)

;; Set custom threshold for user
(define-public (set-user-threshold (threshold uint))
    (begin
        (asserts! (> threshold u0) err-invalid-weight)
        (ok (map-set user-thresholds
            { user: tx-sender }
            { threshold: threshold }
        ))
    )
)

;; Set default weight for a category (owner only)
(define-public (set-category-weight (category (string-ascii 20)) (weight uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> weight u0) err-invalid-weight)
        (asserts! (<= weight u10) err-invalid-weight)
        (ok (map-set category-weights
            { category: category }
            { default-weight: weight }
        ))
    )
)

;; Initialize default category weights
(define-private (init-categories)
    (begin
        (map-set category-weights { category: "errand" } { default-weight: u4 })
        (map-set category-weights { category: "social" } { default-weight: u6 })
        (map-set category-weights { category: "chore" } { default-weight: u5 })
        (map-set category-weights { category: "exercise" } { default-weight: u3 })
        (map-set category-weights { category: "appointment" } { default-weight: u7 })
        true
    )
)

;; Initialize on contract deployment
(init-categories)

