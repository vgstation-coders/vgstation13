#define PERP_LEVEL_ARREST 4
#define PERP_LEVEL_ARREST_MORE 6
#define PERP_LEVEL_TERMINATE 66


//Cant think of a better place for this. Used for prisoner shipments.
#define MAX_PRISONER_LIMIT 1

//Security citations (TicketWriter, PDA app, security records console)
#define CITATION_CAUTION "caution"
#define CITATION_FINE "fine"

#define FINE_STATUS_PENDING "Pending approval"
#define FINE_STATUS_UNPAID "Unpaid"
#define FINE_STATUS_PAID "Paid"
#define FINE_STATUS_APPEALED "Under appeal"
#define FINE_STATUS_VOIDED "Voided"

//Fines totalling more than this per account (cumulatively) need head of security approval, not just security access.
#define FINE_SELF_APPROVE_LIMIT 100
//Hard cap on any fine, regardless of who approves it.
#define FINE_MAX_AMOUNT 10000
//Retry interval for both collecting underfunded fines and refunding voided ones.
#define FINE_COLLECTION_RETRY_DELAY 30 SECONDS
//Minimum time between PDA citation prints, to stop spam-printing paper.
#define CITATION_PRINT_COOLDOWN 5 SECONDS
#define CITATION_PAGE_COLOR "#f6e4ab"
