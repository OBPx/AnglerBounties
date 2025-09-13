;; angler-bounties-ft.clar
;; This contract establishes a bounty system for conservation efforts, such as
;; removing invasive species. Bounties are posted by authorized organizations
;; and paid out in a custom fungible token, '$CONSERVE'.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants and Contract Owner
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u101))
(define-constant ERR_BOUNTY_NOT_FOUND (err u102))
(define-constant ERR_BOUNTY_NOT_ACTIVE (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_ALREADY_CLAIMED (err u105))
(define-constant ERR_INVALID_URI (err u106))
(define-constant ERR_ORG_NOT_REGISTERED (err u107))
(define-constant ERR_ZERO_AMOUNT (err u108))
(define-constant ERR_INVALID_BOUNTY_ID (err u109))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Fungible Token Definition
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-fungible-token CONSERVE)

;; Total supply can be minted by the contract owner for distribution to orgs.
(define-data-var total-supply uint u100000000000000) ;; 1M tokens with 6 decimals
(define-data-var supply-minted bool false)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data Storage
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Map of registered conservation organizations authorized to post bounties.
(define-map registered-orgs principal bool)

;; Bounty structure
(define-map bounties uint {
  creator-org: principal,
  reward-amount: uint,
  target-species: (string-ascii 40),
  is-active: bool,
  details-uri: (string-ascii 128)
})

;; Map to track claims to prevent double-spending.
;; The key is the bounty ID, and the value maps a proof URI to the claimant's principal.
(define-map bounty-claims uint (map (string-ascii 128) principal))

(define-data-var last-bounty-id uint u0)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Administrative Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; --- Initial Token Mint ---
;; Contract owner can mint the initial supply to their wallet for distribution.
;; Can only be called once to prevent double minting.
(define-public (mint-initial-supply)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (not (var-get supply-minted)) ERR_ALREADY_CLAIMED)
    (var-set supply-minted true)
    (ft-mint? CONSERVE (var-get total-supply) CONTRACT_OWNER)
  )
)

;; --- Register an Organization ---
;; Contract owner can authorize an organization to post bounties.
(define-public (register-org (org principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (ok (map-set registered-orgs org true))
  )
)

;; --- Unregister an Organization ---
(define-public (unregister-org (org principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (ok (map-delete registered-orgs org))
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Public Bounty Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; --- Post a new Bounty ---
;; A registered organization can post a new bounty.
;; The organization must have enough $CONSERVE tokens to fund it.
(define-public (post-bounty (reward-amount uint) (target-species (string-ascii 40)) (details-uri (string-ascii 128)))
  (let ((org tx-sender)
        (bounty-id (+ u1 (var-get last-bounty-id))))
    ;; Input validation
    (asserts! (> reward-amount u0) ERR_ZERO_AMOUNT)
    (asserts! (> (len target-species) u0) ERR_INVALID_URI)
    (asserts! (> (len details-uri) u0) ERR_INVALID_URI)
    ;; Authorization checks
    (asserts! (default-to false (map-get? registered-orgs org)) ERR_ORG_NOT_REGISTERED)
    (asserts! (>= (ft-get-balance CONSERVE org) reward-amount) ERR_INSUFFICIENT_FUNDS)

    ;; Lock the funds in the contract
    (try! (ft-transfer? CONSERVE reward-amount org (as-contract tx-sender)))

    ;; Create the bounty
    (map-set bounties bounty-id {
      creator-org: org,
      reward-amount: reward-amount,
      target-species: target-species,
      is-active: true,
      details-uri: details-uri
    })
    (var-set last-bounty-id bounty-id)
    (print { message: "bounty posted", id: bounty-id, org: org, amount: reward-amount })
    (ok bounty-id)
  )
)

;; --- Claim a Bounty ---
;; An angler/hunter submits a proof-of-catch URI to claim a single instance of a bounty.
(define-public (claim-bounty (bounty-id uint) (proof-uri (string-ascii 128)))
  (let ((bounty (unwrap! (map-get? bounties bounty-id) ERR_BOUNTY_NOT_FOUND))
        (claimant tx-sender))

    ;; Input validation
    (asserts! (> bounty-id u0) ERR_INVALID_BOUNTY_ID)
    (asserts! (> (len proof-uri) u0) ERR_INVALID_URI)
    (asserts! (get is-active bounty) ERR_BOUNTY_NOT_ACTIVE)

    ;; Check if this specific proof URI has already been claimed for this bounty
    (let ((existing-claims (default-to {} (map-get? bounty-claims bounty-id))))
      (asserts! (is-none (map-get? existing-claims proof-uri)) ERR_ALREADY_CLAIMED)

      ;; Record the claim
      (map-set bounty-claims bounty-id
        (map-insert existing-claims proof-uri claimant))

      ;; Payout the reward
      (as-contract (try! (ft-transfer? CONSERVE (get reward-amount bounty) tx-sender claimant)))

      (print { message: "bounty claimed", id: bounty-id, claimant: claimant, proof: proof-uri })
      (ok true)
    )
  )
)

;; --- Deactivate a Bounty ---
;; The creating organization can deactivate a bounty and reclaim the remaining funds.
;; This can be used if a bounty is no longer needed.
(define-public (deactivate-bounty (bounty-id uint))
  (let ((bounty (unwrap! (map-get? bounties bounty-id) ERR_BOUNTY_NOT_FOUND)))
    (asserts! (> bounty-id u0) ERR_INVALID_BOUNTY_ID)
    (asserts! (is-eq tx-sender (get creator-org bounty)) ERR_NOT_AUTHORIZED)
    (asserts! (get is-active bounty) ERR_BOUNTY_NOT_ACTIVE)

    ;; Reclaim the funds
    (as-contract (try! (ft-transfer? CONSERVE (get reward-amount bounty) tx-sender (get creator-org bounty))))

    ;; Deactivate the bounty
    (map-set bounties bounty-id (merge bounty { is-active: false }))
    (print { message: "bounty deactivated", id: bounty-id, org: (get creator-org bounty) })
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-Only Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-read-only (get-bounty-details (bounty-id uint))
  (map-get? bounties bounty-id)
)

(define-read-only (get-claim (bounty-id uint) (proof-uri (string-ascii 128)))
  (match (map-get? bounty-claims bounty-id)
    claims-map (map-get? claims-map proof-uri)
    none
  )
)

(define-read-only (get-conserve-balance (who principal))
  (ft-get-balance CONSERVE who)
)

(define-read-only (get-conserve-total-supply)
  (ft-get-total-supply CONSERVE)
)

(define-read-only (is-org-registered (who principal))
  (default-to false (map-get? registered-orgs who))
)

(define-read-only (get-last-bounty-id)
  (var-get last-bounty-id)
)

(define-read-only (get-contract-balance)
  (ft-get-balance CONSERVE (as-contract tx-sender))
)

(define-read-only (has-supply-been-minted)
  (var-get supply-minted)
)