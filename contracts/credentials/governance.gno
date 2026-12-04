package credentials

import "time"
// ProposalID uniquely identifies a governance proposal.
type ProposalID int64

// ProposalAction identifies the action being requested.
type ProposalAction string

const (
	ActionApproveIssuer ProposalAction = "APPROVE_ISSUER"
	ActionDisableIssuer ProposalAction = "DISABLE_ISSUER"
)

// ProposalStatus records the proposal lifecycle.
type ProposalStatus string

const (
	ProposalPending  ProposalStatus = "PENDING"
	ProposalExecuted ProposalStatus = "EXECUTED"
	ProposalExpired  ProposalStatus = "EXPIRED"
	ProposalCancelled ProposalStatus = "CANCELLED"
)

// GovernanceProposal stores a governance request and its approvals.
type GovernanceProposal struct {
	ID                 ProposalID
	Proposer           address
	Action             ProposalAction
	Target             address
	InvalidateExisting bool
	CreatedAt          int64
	ExpiresAt          int64
	EligibleAdmins     [3]address
	Approvals          [3]address
	Status             ProposalStatus
}

// Governance state.
var governanceInitialized bool
var administrators [3]address
var recoveryGuardians [3]address
var nextProposalID ProposalID
var proposals = map[ProposalID]*GovernanceProposal{}

// RecoveryRequest stores an administrator recovery request.
type RecoveryRequest struct {
    ProposedAdmins [3]address
    Proposer       address
    Approvals       [3]address
    CancelApprovals [3]address
    CreatedAt       int64
    ApprovedAt     int64
    ExecuteAfter   int64
    ExpiresAt      int64
    Active         bool
    Executed       bool
    Cancelled      bool
}

// Recovery state.
var recoveryRequest RecoveryRequest

const recoveryApprovalThreshold = 2
const recoveryDelaySeconds int64 = 7 * 24 * 60 * 60
const recoveryExpirySeconds int64 = 14 * 24 * 60 * 60

// recoveryFreezeActive reports whether approved recovery is in its security window.
func recoveryFreezeActive() bool {
    return recoveryRequest.Active &&
        !recoveryRequest.Executed &&
        !recoveryRequest.Cancelled &&
        recoveryRequest.ApprovedAt != 0 &&
        time.Now().Unix() < recoveryRequest.ExpiresAt
}
// isRecoveryGuardian checks whether an address is a registered recovery guardian.
func isRecoveryGuardian(candidate address) bool {
    if !governanceInitialized {
        return false
    }

    for i := 0; i < 3; i++ {
        if recoveryGuardians[i] == candidate {
            return true
        }
    }

    return false
}

// requireRecoveryGuardian restricts recovery actions to registered guardians.
func requireRecoveryGuardian(cur realm) address {
    caller := cur.Previous().Address()

    if !isRecoveryGuardian(caller) {
        panic("permission denied: registered recovery guardian required")
    }

    return caller
}

// validateRecoveryAdmins ensures replacement administrators are valid.
func validateRecoveryAdmins(admins [3]address) {
    for i := 0; i < 3; i++ {
        if admins[i] == "" {
            panic("administrator address cannot be empty")
        }

        if isRecoveryGuardian(admins[i]) {
            panic("administrator cannot also be a recovery guardian")
        }

        for j := i + 1; j < 3; j++ {
            if admins[i] == admins[j] {
                panic("administrator addresses must be distinct")
            }
        }
    }
}

// StartRecovery begins administrator recovery.
// The initiating guardian's approval counts as the first approval.
func StartRecovery(cur realm, newAdmins [3]address) {
    guardian := requireRecoveryGuardian(cur)
    now := time.Now().Unix()

    if recoveryRequest.Active &&
        now < recoveryRequest.ExpiresAt {
        panic("a recovery request is already active")
    }

    validateRecoveryAdmins(newAdmins)

    recoveryRequest = RecoveryRequest{
        ProposedAdmins: newAdmins,
        Proposer:       guardian,
        Approvals:      [3]address{guardian, "", ""},
        CreatedAt:      now,
        ExpiresAt:      now + recoveryExpirySeconds,
        Active:         true,
    }
}

// SetupGovernance configures the three administrators and three
// independent recovery guardians exactly once.
//
// Only the original deployer may perform this initial setup.
func SetupGovernance(
	cur realm,
	admins [3]address,
	guardians [3]address,
) {
	if governanceInitialized {
		panic("governance has already been initialized")
	}

	requireAdmin(cur)

	// All six wallets must be non-empty and distinct.
	for i := 0; i < 3; i++ {
		if admins[i] == "" {
			panic("administrator address cannot be empty")
		}
		if guardians[i] == "" {
			panic("recovery guardian address cannot be empty")
		}

		for j := i + 1; j < 3; j++ {
			if admins[i] == admins[j] {
				panic("administrator addresses must be distinct")
			}
			if guardians[i] == guardians[j] {
				panic("guardian addresses must be distinct")
			}
		}

		for j := 0; j < 3; j++ {
			if admins[i] == guardians[j] {
				panic("administrators and guardians must be separate")
			}
		}
	}

	administrators = admins
	recoveryGuardians = guardians
	governanceInitialized = true
}

// isAdministrator checks whether an address belongs to a registered admin.
func isAdministrator(candidate address) bool {
	if !governanceInitialized {
		return false
	}

	for i := 0; i < 3; i++ {
		if administrators[i] == candidate {
			return true
		}
	}

	return false
}

// requireAdministrator restricts an action to registered administrators.
func requireAdministrator(cur realm) address {
	caller := cur.Previous().Address()

	        if !isAdministrator(caller) {
                panic("permission denied: registered administrator required")
        }

        return caller
}

const proposalLifetimeSeconds int64 = 14 * 24 * 60 * 60

// CreateIssuerProposal creates a proposal to approve or disable an issuer.
func CreateIssuerProposal(
	cur realm,
	action ProposalAction,
	issuerAddress address,
	invalidateExisting bool,
) ProposalID {
        if recoveryFreezeActive() {
                panic("administrator actions frozen during recovery")
        }

        proposer := requireAdministrator(cur)
	if action != ActionApproveIssuer && action != ActionDisableIssuer {
		panic("unsupported governance action")
	}

	if issuerAddress == address("") {
		panic("issuer address is required")
	}

	if issuers[issuerAddress] == nil {
		panic("issuer request not found")
	}

	if action == ActionApproveIssuer && invalidateExisting {
		panic("issuer approval cannot invalidate existing credentials")
	}

	now := time.Now().Unix()
	id := nextProposalID
	nextProposalID++

	proposal := &GovernanceProposal{
		ID:                 id,
		Proposer:           proposer,
		Action:             action,
		Target:             issuerAddress,
		InvalidateExisting: invalidateExisting,
		CreatedAt:          now,
		ExpiresAt:          now + proposalLifetimeSeconds,
		EligibleAdmins:     administrators,
		Status:             ProposalPending,
	}

	proposals[id] = proposal

	return id
}
// ApproveProposal records one administrator's approval.
func ApproveProposal(cur realm, id ProposalID) {
        if recoveryFreezeActive() {
                panic("administrator actions frozen during recovery")
        }

        caller := requireAdministrator(cur)

        proposal := proposals[id]
        if proposal == nil {
                panic("proposal not found")
        }
        if proposal.Status != ProposalPending {
                panic("proposal is not pending")
        }

        now := time.Now().Unix()
        if now >= proposal.ExpiresAt {
                proposal.Status = ProposalExpired
                panic("proposal has expired")
        }

        eligible := false
        for i := 0; i < 3; i++ {
                if proposal.EligibleAdmins[i] == caller {
                        eligible = true
                }
        }
        if !eligible {
                panic("administrator not eligible for this proposal")
        }

        for i := 0; i < 3; i++ {
                if proposal.Approvals[i] == caller {
                        panic("administrator has already approved")
                }
        }

        for i := 0; i < 3; i++ {
                if proposal.Approvals[i] == address("") {
                        proposal.Approvals[i] = caller
                        return
                }
        }

        panic("approval slots are full")
}

/// approvalCount returns the number of distinct eligible administrator approvals.
func approvalCount(proposal *GovernanceProposal) int {
        count := 0

        for i := 0; i < 3; i++ {
                approver := proposal.Approvals[i]
                if approver == address("") {
                        continue
                }

                eligible := false
                for j := 0; j < 3; j++ {
                        if proposal.EligibleAdmins[j] == approver {
                                eligible = true
                                break
                        }
                }

                if !eligible {
                        return -1
                }

                for j := 0; j < i; j++ {
                        if proposal.Approvals[j] == approver {
                                return -1
                        }
                }

                count++
        }

        return count
}

// ExecuteProposal executes a proposal after all three administrators approve.
// Execution is permissionless once the approval threshold is met.
func ExecuteProposal(cur realm, id ProposalID) {
        if recoveryFreezeActive() {
                panic("administrator actions frozen during recovery")
        }

        proposal := proposals[id]
        if proposal == nil {
                panic("proposal not found")
        }
        if proposal.Status != ProposalPending {
                panic("proposal is not pending")
        }

        now := time.Now().Unix()
        if now >= proposal.ExpiresAt {
                proposal.Status = ProposalExpired
                panic("proposal has expired")
        }

        if approvalCount(proposal) != 3 {
                panic("proposal requires three approvals")
        }

        if !governanceInitialized {
                panic("governance is not initialized")
        }

        switch proposal.Action {
        case ActionApproveIssuer:
                approveIssuerInternal(proposal.Target)
        case ActionDisableIssuer:
                disableIssuerInternal(proposal.Target, proposal.InvalidateExisting)
        default:
                panic("unsupported proposal action")
        }

        proposal.Status = ProposalExecuted
}
// ApproveRecovery records approval from a second distinct guardian.
// The second approval starts the seven-day security delay.
func ApproveRecovery(cur realm) {
    guardian := requireRecoveryGuardian(cur)

        if !recoveryRequest.Active ||
        recoveryRequest.Executed ||
        recoveryRequest.Cancelled {
        panic("no active recovery request")
    }

    now := time.Now().Unix()

    if recoveryRequest.ApprovedAt != 0 {
        panic("recovery already has two approvals")
    }

    if now >= recoveryRequest.ExpiresAt {
        panic("recovery request has expired")
    }

    for i := 0; i < 3; i++ {
        if recoveryRequest.Approvals[i] == guardian {
            panic("guardian has already approved recovery")
        }
    }

    for i := 0; i < 3; i++ {
        if recoveryRequest.Approvals[i] == "" {
            recoveryRequest.Approvals[i] = guardian
            break
        }
    }

    count := 0
    for i := 0; i < 3; i++ {
        if recoveryRequest.Approvals[i] != "" {
            count++
        }
    }

    if count == recoveryApprovalThreshold {
        recoveryRequest.ApprovedAt = now
        recoveryRequest.ExecuteAfter = now + recoveryDelaySeconds
        recoveryRequest.ExpiresAt = now + recoveryExpirySeconds
    }
}
// WithdrawRecovery allows the initiating guardian to withdraw
// recovery before a second guardian approves.
func WithdrawRecovery(cur realm) {
    guardian := requireRecoveryGuardian(cur)

    if !recoveryRequest.Active ||
        recoveryRequest.Executed ||
        recoveryRequest.Cancelled {
        panic("no active recovery request")
    }

    if recoveryRequest.Proposer != guardian {
        panic("only the recovery proposer can withdraw")
    }

    if recoveryRequest.ApprovedAt != 0 {
        panic("recovery cannot be withdrawn after second approval")
    }

    recoveryRequest.Active = false
    recoveryRequest.Cancelled = true
}
// ApproveRecoveryCancellation records a guardian's approval to cancel
// an already-approved recovery request. Two guardians are required.
func ApproveRecoveryCancellation(cur realm) {
    guardian := requireRecoveryGuardian(cur)

    if !recoveryRequest.Active ||
        recoveryRequest.Executed ||
        recoveryRequest.Cancelled {
        panic("no active recovery request")
    }

    if recoveryRequest.ApprovedAt == 0 {
        panic("recovery has not received two approvals")
    }

    if time.Now().Unix() >= recoveryRequest.ExpiresAt {
        panic("recovery request has expired")
    }

    for i := 0; i < 3; i++ {
        if recoveryRequest.CancelApprovals[i] == guardian {
            panic("guardian has already approved cancellation")
        }
    }

    for i := 0; i < 3; i++ {
        if recoveryRequest.CancelApprovals[i] == "" {
            recoveryRequest.CancelApprovals[i] = guardian
            break
        }
    }

    count := 0
    for i := 0; i < 3; i++ {
        if recoveryRequest.CancelApprovals[i] != "" {
            count++
        }
    }

    if count >= recoveryApprovalThreshold {
        recoveryRequest.Active = false
        recoveryRequest.Cancelled = true
    }
}
// ExecuteRecovery replaces the administrator set after the security delay.
// Anyone may execute once the recovery has been fully approved.
func ExecuteRecovery(cur realm) {
    if !recoveryRequest.Active ||
        recoveryRequest.Executed ||
        recoveryRequest.Cancelled {
        panic("no active recovery request")
    }

    if recoveryRequest.ApprovedAt == 0 {
        panic("recovery requires two guardian approvals")
    }

    now := time.Now().Unix()

    if now < recoveryRequest.ExecuteAfter {
        panic("recovery security delay has not passed")
    }

    if now >= recoveryRequest.ExpiresAt {
        panic("recovery request has expired")
    }

        count := 0
    for i := 0; i < 3; i++ {
        approval := recoveryRequest.Approvals[i]

        if approval == "" {
            continue
        }

        if !isRecoveryGuardian(approval) {
            panic("recovery approval is not from a registered guardian")
        }

        for j := 0; j < i; j++ {
            if recoveryRequest.Approvals[j] == approval {
                panic("duplicate recovery guardian approval")
            }
        }

        count++
    }

    if count < recoveryApprovalThreshold {
        panic("recovery requires two guardian approvals")
    }

    // Replace the administrator set.
    administrators = recoveryRequest.ProposedAdmins

    // Cancel all proposals from the previous administrator set.
    for _, proposal := range proposals {
        if proposal.Status == ProposalPending {
            proposal.Status = ProposalCancelled
        }
    }

    recoveryRequest.Active = false
    recoveryRequest.Executed = true
}
