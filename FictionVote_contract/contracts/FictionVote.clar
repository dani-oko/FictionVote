;; title: FictionVote
;; version: 1.0.0
;; summary: Interactive fiction voting platform for creative writing development
;; description: Enables reader participation in narrative choices and chapter prioritization through token-weighted voting

;; traits
;;

;; token definitions
;; Governance token for weighted voting
(define-fungible-token fiction-vote-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-voting-closed (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-invalid-option (err u105))
(define-constant err-insufficient-tokens (err u106))
(define-constant err-story-not-active (err u107))
(define-constant err-chapter-not-active (err u108))
(define-constant err-invalid-input (err u109))

;; data vars
(define-data-var story-id-nonce uint u0)
(define-data-var chapter-id-nonce uint u0)
(define-data-var vote-id-nonce uint u0)
(define-data-var token-price uint u1000000) ;; 1 STX = 1,000,000 microSTX per token

;; data maps

;; Story metadata
(define-map stories
    { story-id: uint }
    {
        author: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        is-active: bool,
        created-at: uint,
        total-chapters: uint
    }
)

;; Chapter metadata
(define-map chapters
    { chapter-id: uint }
    {
        story-id: uint,
        author: principal,
        title: (string-ascii 100),
        content-hash: (buff 32),
        is-active: bool,
        created-at: uint,
        priority-votes: uint
    }
)

;; Voting sessions for narrative choices
(define-map voting-sessions
    { vote-id: uint }
    {
        story-id: uint,
        chapter-id: uint,
        creator: principal,
        question: (string-ascii 200),
        option-count: uint,
        start-block: uint,
        end-block: uint,
        is-finalized: bool,
        winning-option: uint
    }
)

;; Vote options for each voting session
(define-map vote-options
    { vote-id: uint, option-id: uint }
    {
        description: (string-ascii 200),
        total-votes: uint
    }
)

;; Track individual votes (prevents double voting)
(define-map user-votes
    { vote-id: uint, voter: principal }
    {
        option-id: uint,
        weight: uint
    }
)

;; Chapter priority votes from users
(define-map chapter-priority-votes
    { chapter-id: uint, voter: principal }
    {
        weight: uint
    }
)

;; User token balances for weighted voting
(define-map user-voting-power
    { user: principal }
    {
        total-tokens: uint,
        locked-tokens: uint
    }
)

;; public functions

;; Purchase voting tokens with STX
(define-public (purchase-tokens (amount uint))
    (let
        (
            (cost (* amount (var-get token-price)))
            (current-power (default-to { total-tokens: u0, locked-tokens: u0 } (map-get? user-voting-power { user: tx-sender })))
        )
        (try! (stx-transfer? cost tx-sender contract-owner))
        (try! (ft-mint? fiction-vote-token amount tx-sender))
        (map-set user-voting-power
            { user: tx-sender }
            {
                total-tokens: (+ (get total-tokens current-power) amount),
                locked-tokens: (get locked-tokens current-power)
            }
        )
        (ok amount)
    )
)

;; Create a new story
(define-public (create-story (title (string-ascii 100)) (description (string-ascii 500)))
    (let
        (
            (new-story-id (+ (var-get story-id-nonce) u1))
        )
        (asserts! (> (len title) u0) err-invalid-input)
        (map-set stories
            { story-id: new-story-id }
            {
                author: tx-sender,
                title: title,
                description: description,
                is-active: true,
                created-at: stacks-block-height,
                total-chapters: u0
            }
        )
        (var-set story-id-nonce new-story-id)
        (ok new-story-id)
    )
)

;; Create a new chapter for a story
(define-public (create-chapter (story-id uint) (title (string-ascii 100)) (content-hash (buff 32)))
    (let
        (
            (story (unwrap! (map-get? stories { story-id: story-id }) err-not-found))
            (new-chapter-id (+ (var-get chapter-id-nonce) u1))
        )
        (asserts! (get is-active story) err-story-not-active)
        (asserts! (is-eq (get author story) tx-sender) err-owner-only)
        (asserts! (> (len title) u0) err-invalid-input)
        (map-set chapters
            { chapter-id: new-chapter-id }
            {
                story-id: story-id,
                author: tx-sender,
                title: title,
                content-hash: content-hash,
                is-active: true,
                created-at: stacks-block-height,
                priority-votes: u0
            }
        )
        (map-set stories
            { story-id: story-id }
            (merge story { total-chapters: (+ (get total-chapters story) u1) })
        )
        (var-set chapter-id-nonce new-chapter-id)
        (ok new-chapter-id)
    )
)

;; Create a voting session for narrative choices
(define-public (create-voting-session
    (story-id uint)
    (chapter-id uint)
    (question (string-ascii 200))
    (options (list 10 (string-ascii 200)))
    (duration-blocks uint))
    (let
        (
            (story (unwrap! (map-get? stories { story-id: story-id }) err-not-found))
            (chapter (unwrap! (map-get? chapters { chapter-id: chapter-id }) err-not-found))
            (new-vote-id (+ (var-get vote-id-nonce) u1))
            (option-count (len options))
        )
        (asserts! (get is-active story) err-story-not-active)
        (asserts! (get is-active chapter) err-chapter-not-active)
        (asserts! (is-eq (get author story) tx-sender) err-owner-only)
        (asserts! (> option-count u1) err-invalid-input)
        (asserts! (> (len question) u0) err-invalid-input)

        (map-set voting-sessions
            { vote-id: new-vote-id }
            {
                story-id: story-id,
                chapter-id: chapter-id,
                creator: tx-sender,
                question: question,
                option-count: option-count,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                is-finalized: false,
                winning-option: u0
            }
        )

        ;; Initialize vote options using fold
        (fold init-single-option options { vote-id: new-vote-id, index: u0 })

        (var-set vote-id-nonce new-vote-id)
        (ok new-vote-id)
    )
)

;; Cast a token-weighted vote on a narrative choice
(define-public (cast-vote (vote-id uint) (option-id uint) (token-amount uint))
    (let
        (
            (session (unwrap! (map-get? voting-sessions { vote-id: vote-id }) err-not-found))
            (user-power (unwrap! (map-get? user-voting-power { user: tx-sender }) err-insufficient-tokens))
            (available-tokens (- (get total-tokens user-power) (get locked-tokens user-power)))
            (option (unwrap! (map-get? vote-options { vote-id: vote-id, option-id: option-id }) err-invalid-option))
        )
        (asserts! (is-none (map-get? user-votes { vote-id: vote-id, voter: tx-sender })) err-already-voted)
        (asserts! (not (get is-finalized session)) err-voting-closed)
        (asserts! (<= stacks-block-height (get end-block session)) err-voting-closed)
        (asserts! (>= stacks-block-height (get start-block session)) err-voting-closed)
        (asserts! (< option-id (get option-count session)) err-invalid-option)
        (asserts! (>= available-tokens token-amount) err-insufficient-tokens)
        (asserts! (> token-amount u0) err-invalid-input)

        ;; Record the vote
        (map-set user-votes
            { vote-id: vote-id, voter: tx-sender }
            { option-id: option-id, weight: token-amount }
        )

        ;; Update option vote count
        (map-set vote-options
            { vote-id: vote-id, option-id: option-id }
            {
                description: (get description option),
                total-votes: (+ (get total-votes option) token-amount)
            }
        )

        ;; Lock the tokens used for voting
        (map-set user-voting-power
            { user: tx-sender }
            {
                total-tokens: (get total-tokens user-power),
                locked-tokens: (+ (get locked-tokens user-power) token-amount)
            }
        )

        (ok true)
    )
)

;; Vote for chapter priority (which chapter should be written next)
(define-public (vote-chapter-priority (chapter-id uint) (token-amount uint))
    (let
        (
            (chapter (unwrap! (map-get? chapters { chapter-id: chapter-id }) err-not-found))
            (user-power (unwrap! (map-get? user-voting-power { user: tx-sender }) err-insufficient-tokens))
            (available-tokens (- (get total-tokens user-power) (get locked-tokens user-power)))
            (existing-vote (map-get? chapter-priority-votes { chapter-id: chapter-id, voter: tx-sender }))
        )
        (asserts! (get is-active chapter) err-chapter-not-active)
        (asserts! (>= available-tokens token-amount) err-insufficient-tokens)
        (asserts! (> token-amount u0) err-invalid-input)
        (asserts! (is-none existing-vote) err-already-voted)

        ;; Record priority vote
        (map-set chapter-priority-votes
            { chapter-id: chapter-id, voter: tx-sender }
            { weight: token-amount }
        )

        ;; Update chapter priority
        (map-set chapters
            { chapter-id: chapter-id }
            (merge chapter { priority-votes: (+ (get priority-votes chapter) token-amount) })
        )

        ;; Lock tokens
        (map-set user-voting-power
            { user: tx-sender }
            {
                total-tokens: (get total-tokens user-power),
                locked-tokens: (+ (get locked-tokens user-power) token-amount)
            }
        )

        (ok true)
    )
)

;; Finalize a voting session and determine winner
(define-public (finalize-voting-session (vote-id uint))
    (let
        (
            (session (unwrap! (map-get? voting-sessions { vote-id: vote-id }) err-not-found))
            (winning-result (find-winning-option vote-id (get option-count session)))
            (winning-option-id (get winner winning-result))
        )
        (asserts! (> stacks-block-height (get end-block session)) err-voting-closed)
        (asserts! (not (get is-finalized session)) err-already-exists)

        (map-set voting-sessions
            { vote-id: vote-id }
            (merge session { is-finalized: true, winning-option: winning-option-id })
        )

        (ok winning-option-id)
    )
)

;; Unlock tokens after voting session ends
(define-public (unlock-tokens (vote-id uint))
    (let
        (
            (session (unwrap! (map-get? voting-sessions { vote-id: vote-id }) err-not-found))
            (user-vote (unwrap! (map-get? user-votes { vote-id: vote-id, voter: tx-sender }) err-not-found))
            (user-power (unwrap! (map-get? user-voting-power { user: tx-sender }) err-not-found))
        )
        (asserts! (get is-finalized session) err-voting-closed)

        (map-set user-voting-power
            { user: tx-sender }
            {
                total-tokens: (get total-tokens user-power),
                locked-tokens: (- (get locked-tokens user-power) (get weight user-vote))
            }
        )

        (ok true)
    )
)

;; Toggle story active status (author only)
(define-public (toggle-story-status (story-id uint))
    (let
        (
            (story (unwrap! (map-get? stories { story-id: story-id }) err-not-found))
        )
        (asserts! (is-eq (get author story) tx-sender) err-owner-only)
        (map-set stories
            { story-id: story-id }
            (merge story { is-active: (not (get is-active story)) })
        )
        (ok true)
    )
)

;; Update token price (contract owner only)
(define-public (set-token-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-price u0) err-invalid-input)
        (var-set token-price new-price)
        (ok true)
    )
)

;; read only functions

;; Get story details
(define-read-only (get-story (story-id uint))
    (map-get? stories { story-id: story-id })
)

;; Get chapter details
(define-read-only (get-chapter (chapter-id uint))
    (map-get? chapters { chapter-id: chapter-id })
)

;; Get voting session details
(define-read-only (get-voting-session (vote-id uint))
    (map-get? voting-sessions { vote-id: vote-id })
)

;; Get vote option details
(define-read-only (get-vote-option (vote-id uint) (option-id uint))
    (map-get? vote-options { vote-id: vote-id, option-id: option-id })
)

;; Get user's vote on a session
(define-read-only (get-user-vote (vote-id uint) (voter principal))
    (map-get? user-votes { vote-id: vote-id, voter: voter })
)

;; Get user's voting power
(define-read-only (get-user-voting-power (user principal))
    (default-to
        { total-tokens: u0, locked-tokens: u0 }
        (map-get? user-voting-power { user: user })
    )
)

;; Get available (unlocked) voting power
(define-read-only (get-available-voting-power (user principal))
    (let
        (
            (power (get-user-voting-power user))
        )
        (- (get total-tokens power) (get locked-tokens power))
    )
)

;; Get chapter priority vote from user
(define-read-only (get-chapter-priority-vote (chapter-id uint) (voter principal))
    (map-get? chapter-priority-votes { chapter-id: chapter-id, voter: voter })
)

;; Get current token price
(define-read-only (get-token-price)
    (var-get token-price)
)

;; Get total stories created
(define-read-only (get-total-stories)
    (var-get story-id-nonce)
)

;; Get total chapters created
(define-read-only (get-total-chapters)
    (var-get chapter-id-nonce)
)

;; Get total voting sessions created
(define-read-only (get-total-voting-sessions)
    (var-get vote-id-nonce)
)

;; Check if voting session is active
(define-read-only (is-voting-active (vote-id uint))
    (match (map-get? voting-sessions { vote-id: vote-id })
        session (and
            (not (get is-finalized session))
            (>= stacks-block-height (get start-block session))
            (<= stacks-block-height (get end-block session))
        )
        false
    )
)

;; Get user's token balance
(define-read-only (get-token-balance (user principal))
    (ft-get-balance fiction-vote-token user)
)

;; private functions

;; Initialize a single vote option (used with fold)
(define-private (init-single-option
    (option-desc (string-ascii 200))
    (state { vote-id: uint, index: uint }))
    (begin
        (map-set vote-options
            { vote-id: (get vote-id state), option-id: (get index state) }
            { description: option-desc, total-votes: u0 }
        )
        { vote-id: (get vote-id state), index: (+ (get index state) u1) }
    )
)

;; Find the winning option (option with most votes)
(define-private (find-winning-option (vote-id uint) (option-count uint))
    (fold check-option-winner
        (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
        { vote-id: vote-id, option-count: option-count, winner: u0, max-votes: u0 }
    )
)

;; Helper to check if an option is the winner
(define-private (check-option-winner
    (option-id uint)
    (state { vote-id: uint, option-count: uint, winner: uint, max-votes: uint }))
    (if (< option-id (get option-count state))
        (match (map-get? vote-options { vote-id: (get vote-id state), option-id: option-id })
            option (if (> (get total-votes option) (get max-votes state))
                (merge state { winner: option-id, max-votes: (get total-votes option) })
                state
            )
            state
        )
        state
    )
)
