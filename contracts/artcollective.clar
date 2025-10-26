;; ArtCollective - Decentralized Artist Support & NFT Marketplace

(define-trait artwork-nft-trait
  (
    (transfer (uint principal principal) (response bool uint))
    (get-owner (uint) (response (optional principal) uint))
    (get-last-token-id () (response uint uint))
    (get-token-uri (uint) (response (optional (string-utf8 256)) uint))
  )
)

(define-constant ERR-CURATOR-ONLY (err u900))
(define-constant ERR-BID-TOO-LOW (err u901))
(define-constant ERR-OPERATION-INVALID (err u902))
(define-constant ERR-MASTERPIECE-BONUS-TAKEN (err u903))
(define-constant ERR-COLLECTOR-INVALID (err u904))
(define-constant ERR-GALLERY-CLOSED (err u905))
(define-constant ERR-SALE-FAILED (err u906))
(define-constant ERR-COLLECTION-SMALL (err u907))
(define-constant ERR-TOKEN-ISSUE (err u908))
(define-constant ERR-COLLECTOR-NOT-FOUND (err u909))
(define-constant ERR-PRICE-ZERO (err u910))
(define-constant ERR-INSUFFICIENT-CREDITS (err u911))
(define-constant ERR-ALREADY-FEATURED (err u912))
(define-constant ERR-NO-REFERRAL-SELF (err u913))

(define-constant gallery-curator tx-sender)
(define-constant artwork-uri "https://artcollective.gallery/piece")
(define-constant masterpiece-threshold u35)
(define-constant patronage-percentage u13)
(define-constant exhibition-cycle-blocks u2016)
(define-constant referral-bonus u50000)
(define-constant featured-artist-cost u1000000)

(define-data-var listing-price uint u2500000)
(define-data-var gallery-sales uint u0)
(define-data-var collector-base uint u0)
(define-data-var gallery-active bool true)
(define-data-var artwork-id-sequence uint u0)

(define-map collector-profile 
    principal 
    {
        total-spent: uint,
        pieces-collected: uint,
        last-purchase-block: uint,
        masterpiece-bonus-claimed: bool,
        exhibition-visits: uint
    }
)

(define-map sales-ledger 
    uint 
    {
        collector: principal,
        sale-price: uint,
        sold-at: uint,
        artwork-id: uint,
        art-medium: (optional (string-ascii 64))
    }
)

(define-map featured-artists
    principal
    {
        featured-at: uint,
        featured-until: uint,
        total-sales-while-featured: uint
    }
)

(define-map referral-tracker
    principal
    {
        referred-by: (optional principal),
        referrals-made: uint,
        referral-rewards: uint
    }
)

(define-fungible-token patronage-credits)

(define-private (is-curator)
    (is-eq tx-sender gallery-curator)
)

(define-private (get-collector-data (patron principal))
    (default-to 
        {
            total-spent: u0,
            pieces-collected: u0,
            last-purchase-block: u0,
            masterpiece-bonus-claimed: false,
            exhibition-visits: u0
        }
        (map-get? collector-profile patron)
    )
)

(define-private (update-collector-stats (patron principal) (price uint))
    (let (
        (profile (get-collector-data patron))
        (pieces (+ (get pieces-collected profile) u1))
        (spent (+ (get total-spent profile) price))
        (visits (get exhibition-visits profile))
        (last-purchase (get last-purchase-block profile))
        (new-visits (if (< (- block-height last-purchase) exhibition-cycle-blocks)
            (+ visits u1)
            u1))
    )
    (map-set collector-profile 
        patron
        {
            total-spent: spent,
            pieces-collected: pieces,
            last-purchase-block: block-height,
            masterpiece-bonus-claimed: (get masterpiece-bonus-claimed profile),
            exhibition-visits: new-visits
        }
    ))
)

(define-public (purchase-artwork (price uint) (medium (optional (string-ascii 64))))
    (begin
        (asserts! (var-get gallery-active) ERR-GALLERY-CLOSED)
        (asserts! (> price u0) ERR-PRICE-ZERO)
        (asserts! (>= price (var-get listing-price)) ERR-BID-TOO-LOW)
        
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        
        (var-set gallery-sales (+ (var-get gallery-sales) price))
        (update-collector-stats tx-sender price)
        
        (try! (ft-mint? patronage-credits price tx-sender))
        
        (map-set sales-ledger 
            (var-get artwork-id-sequence)
            {
                collector: tx-sender,
                sale-price: price,
                sold-at: block-height,
                artwork-id: (var-get artwork-id-sequence),
                art-medium: medium
            }
        )
        
        (var-set artwork-id-sequence (+ (var-get artwork-id-sequence) u1))
        
        (if (is-eq (get pieces-collected (get-collector-data tx-sender)) u1)
            (var-set collector-base (+ (var-get collector-base) u1))
            true
        )
        
        (ok true)
    )
)

(define-public (claim-masterpiece-bonus)
    (let (
        (profile (get-collector-data tx-sender))
    )
    (begin
        (asserts! (var-get gallery-active) ERR-GALLERY-CLOSED)
        (asserts! (>= (get total-spent profile) 
            (* (var-get listing-price) masterpiece-threshold)) 
            ERR-COLLECTION-SMALL)
        (asserts! (not (get masterpiece-bonus-claimed profile)) ERR-MASTERPIECE-BONUS-TAKEN)
        
        (map-set collector-profile 
            tx-sender
            (merge profile { masterpiece-bonus-claimed: true })
        )
        
        (try! (ft-mint? patronage-credits 
            (/ (get total-spent profile) patronage-percentage) 
            tx-sender))
        
        (ok true)
    ))
)

(define-public (adjust-listing-price (new-price uint))
    (begin
        (asserts! (is-curator) ERR-CURATOR-ONLY)
        (asserts! (> new-price u0) ERR-PRICE-ZERO)
        (var-set listing-price new-price)
        (ok true)
    )
)

(define-public (toggle-gallery-status)
    (begin
        (asserts! (is-curator) ERR-CURATOR-ONLY)
        (var-set gallery-active (not (var-get gallery-active)))
        (ok true)
    )
)

(define-public (withdraw-sales (amount uint))
    (begin
        (asserts! (is-curator) ERR-CURATOR-ONLY)
        (asserts! (> amount u0) ERR-PRICE-ZERO)
        (try! (as-contract (stx-transfer? amount tx-sender gallery-curator)))
        (ok true)
    )
)

;; NEW FUNCTION 1: Purchase artwork with referral bonus
(define-public (purchase-with-referral (price uint) (medium (optional (string-ascii 64))) (referrer principal))
    (begin
        (asserts! (var-get gallery-active) ERR-GALLERY-CLOSED)
        (asserts! (> price u0) ERR-PRICE-ZERO)
        (asserts! (>= price (var-get listing-price)) ERR-BID-TOO-LOW)
        (asserts! (not (is-eq tx-sender referrer)) ERR-NO-REFERRAL-SELF)
        
        ;; Process the purchase
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        
        (var-set gallery-sales (+ (var-get gallery-sales) price))
        (update-collector-stats tx-sender price)
        
        (try! (ft-mint? patronage-credits price tx-sender))
        
        ;; Handle referral tracking
        (let (
            (referrer-data (default-to 
                { referred-by: none, referrals-made: u0, referral-rewards: u0 }
                (map-get? referral-tracker referrer)))
        )
            ;; Update referrer's stats
            (map-set referral-tracker
                referrer
                {
                    referred-by: (get referred-by referrer-data),
                    referrals-made: (+ (get referrals-made referrer-data) u1),
                    referral-rewards: (+ (get referral-rewards referrer-data) referral-bonus)
                }
            )
            
            ;; Give bonus to referrer
            (try! (ft-mint? patronage-credits referral-bonus referrer))
            
            ;; Set referred-by for new collector
            (map-set referral-tracker
                tx-sender
                {
                    referred-by: (some referrer),
                    referrals-made: u0,
                    referral-rewards: u0
                }
            )
        )
        
        (map-set sales-ledger 
            (var-get artwork-id-sequence)
            {
                collector: tx-sender,
                sale-price: price,
                sold-at: block-height,
                artwork-id: (var-get artwork-id-sequence),
                art-medium: medium
            }
        )
        
        (var-set artwork-id-sequence (+ (var-get artwork-id-sequence) u1))
        
        (if (is-eq (get pieces-collected (get-collector-data tx-sender)) u1)
            (var-set collector-base (+ (var-get collector-base) u1))
            true
        )
        
        (ok true)
    )
)

;; NEW FUNCTION 2: Become a featured artist (using patronage credits)
(define-public (become-featured-artist (duration-blocks uint))
    (let (
        (total-cost (* featured-artist-cost duration-blocks))
        (existing-feature (map-get? featured-artists tx-sender))
    )
    (begin
        (asserts! (var-get gallery-active) ERR-GALLERY-CLOSED)
        
        ;; Check if already featured and not expired
        (match existing-feature
            feature (asserts! (< (get featured-until feature) block-height) ERR-ALREADY-FEATURED)
            true
        )
        
        ;; Burn patronage credits
        (try! (ft-burn? patronage-credits total-cost tx-sender))
        
        ;; Set featured artist status
        (map-set featured-artists
            tx-sender
            {
                featured-at: block-height,
                featured-until: (+ block-height duration-blocks),
                total-sales-while-featured: u0
            }
        )
        
        (ok true)
    ))
)

;; NEW FUNCTION 3: Batch purchase multiple artworks with discount
(define-public (batch-purchase-artworks (quantity uint) (price-per-piece uint))
    (let (
        (total-price (* quantity price-per-piece))
        (discount-multiplier (if (>= quantity u5) u90 u100)) ;; 10% discount for 5+ pieces
        (final-price (/ (* total-price discount-multiplier) u100))
    )
    (begin
        (asserts! (var-get gallery-active) ERR-GALLERY-CLOSED)
        (asserts! (> quantity u0) ERR-OPERATION-INVALID)
        (asserts! (>= price-per-piece (var-get listing-price)) ERR-BID-TOO-LOW)
        
        ;; Process payment
        (try! (stx-transfer? final-price tx-sender (as-contract tx-sender)))
        
        (var-set gallery-sales (+ (var-get gallery-sales) final-price))
        
        ;; Update collector stats with total purchase
        (let (
            (profile (get-collector-data tx-sender))
            (new-pieces (+ (get pieces-collected profile) quantity))
            (new-spent (+ (get total-spent profile) final-price))
        )
            (map-set collector-profile 
                tx-sender
                {
                    total-spent: new-spent,
                    pieces-collected: new-pieces,
                    last-purchase-block: block-height,
                    masterpiece-bonus-claimed: (get masterpiece-bonus-claimed profile),
                    exhibition-visits: (+ (get exhibition-visits profile) u1)
                }
            )
        )
        
        ;; Mint patronage credits for the purchase
        (try! (ft-mint? patronage-credits final-price tx-sender))
        
        ;; Record the batch purchase
        (map-set sales-ledger 
            (var-get artwork-id-sequence)
            {
                collector: tx-sender,
                sale-price: final-price,
                sold-at: block-height,
                artwork-id: (var-get artwork-id-sequence),
                art-medium: (some "batch-purchase")
            }
        )
        
        (var-set artwork-id-sequence (+ (var-get artwork-id-sequence) u1))
        
        (if (is-eq (get pieces-collected (get-collector-data tx-sender)) quantity)
            (var-set collector-base (+ (var-get collector-base) u1))
            true
        )
        
        (ok { quantity: quantity, final-price: final-price, discount-applied: (not (is-eq discount-multiplier u100)) })
    ))
)

(define-read-only (get-collector-info (patron principal))
    (match (map-get? collector-profile patron)
        info (ok info)
        ERR-COLLECTOR-NOT-FOUND
    )
)

(define-read-only (get-sale-record (id uint))
    (match (map-get? sales-ledger id)
        record (ok record)
        ERR-COLLECTOR-NOT-FOUND
    )
)

(define-read-only (get-featured-artist-status (artist principal))
    (ok (map-get? featured-artists artist))
)

(define-read-only (get-referral-stats (user principal))
    (ok (map-get? referral-tracker user))
)

(define-read-only (gallery-stats)
    (ok {
        total-sales: (var-get gallery-sales),
        collector-base: (var-get collector-base),
        listing-price: (var-get listing-price),
        gallery-active: (var-get gallery-active),
        total-artworks: (var-get artwork-id-sequence)
    })
)