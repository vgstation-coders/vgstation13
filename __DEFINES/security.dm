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

//Fines at or under this amount can be approved with general security access. Above it, head of security access is required.
//This also applies cumulatively: once an account's own security-approved fines add up past this, further ones need head of security approval too.
#define FINE_SELF_APPROVE_LIMIT 100
//No fine, however approved, can ever be issued for more than this.
#define FINE_MAX_AMOUNT 10000
//How often an unpaid fine with an underfunded account retries collecting the rest of what's owed.
#define FINE_COLLECTION_RETRY_DELAY 30 SECONDS
//Minimum time between citation prints from the PDA app, to stop spam-printing paper.
#define CITATION_PRINT_COOLDOWN 5 SECONDS