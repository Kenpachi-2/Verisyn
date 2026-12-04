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
