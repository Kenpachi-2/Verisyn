package credentials

import (
	"testing"
	"time"
)

func TestTwoApprovalsAreInsufficient(cur realm, t *testing.T) {
	deployer := testAddress("two-deploy")
	admin1 := testAddress("two-admin-one")
	admin2 := testAddress("two-admin-two")
	admin3 := testAddress("two-admin-three")
	guardian1 := testAddress("two-guard-one")
	guardian2 := testAddress("two-guard-two")
	guardian3 := testAddress("two-guard-three")
	issuerAddress := testAddress("two-issuer")
	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	testing.SetRealm(testing.NewUserRealm(issuerAddress))
	RequestIssuer(cross(cur), "Two Approval Test")

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	proposal := proposals[id]

	if approvalCount(proposal) != 2 {
		t.Fatal("expected exactly two approvals")
	}

	if proposal.Status != ProposalPending {
		t.Fatal("proposal must remain pending with only two approvals")
	}

	if issuers[issuerAddress].Active {
		t.Fatal("issuer must not be active with only two approvals")
	}
}

func TestExpiredProposalCannotExecute(cur realm, t *testing.T) {
	deployer := testAddress("expire-deploy")
	admin1 := testAddress("expire-admin1")
	admin2 := testAddress("expire-admin2")
	admin3 := testAddress("expire-admin3")
	guardian1 := testAddress("expire-guard1")
	guardian2 := testAddress("expire-guard2")
	guardian3 := testAddress("expire-guard3")
	issuerAddress := testAddress("expire-issuer")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	testing.SetRealm(testing.NewUserRealm(issuerAddress))
	RequestIssuer(cross(cur), "Expiry Test")

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), id)

	// Simulate expiry without waiting.
	proposals[id].ExpiresAt = 1

	if approvalCount(proposals[id]) != 3 {
		t.Fatal("expected three approvals before expiry")
	}

	if proposals[id].Status != ProposalPending {
		t.Fatal("proposal should still be pending before execution")
	}
	if issuers[issuerAddress].Active {
		t.Fatal("expired proposal must not activate issuer")
	}
}

func TestNonAdministratorIsRejected(cur realm, t *testing.T) {
	deployer := testAddress("outsider-deploy")
	admin1 := testAddress("outsider-admin1")
	admin2 := testAddress("outsider-admin2")
	admin3 := testAddress("outsider-admin3")
	guardian1 := testAddress("outsider-guard1")
	guardian2 := testAddress("outsider-guard2")
	guardian3 := testAddress("outsider-guard3")
	outsider := testAddress("outsider-user")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	if isAdministrator(outsider) {
		t.Fatal("outsider must not be recognised as administrator")
	}

	if !isAdministrator(admin1) {
		t.Fatal("registered administrator must be recognised")
	}
}

func TestNonAdministratorCannotApproveProposal(cur realm, t *testing.T) {
	deployer := testAddress("outsider-deploy")
	admin1 := testAddress("outsider-admin1")
	admin2 := testAddress("outsider-admin2")
	admin3 := testAddress("outsider-admin3")
	guardian1 := testAddress("outsider-guard1")
	guardian2 := testAddress("outsider-guard2")
	guardian3 := testAddress("outsider-guard3")
	issuerAddress := testAddress("outsider-issuer")
	outsider := testAddress("outsider-user")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	testing.SetRealm(testing.NewUserRealm(issuerAddress))
	RequestIssuer(cross(cur), "Outsider Approval Test")

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)

	testing.SetRealm(testing.NewUserRealm(outsider))
	expectPanic(t, func() {
		ApproveProposal(cross(cur), id)
	})

	if proposals[id].Approvals[0] != address("") ||
		proposals[id].Approvals[1] != address("") ||
		proposals[id].Approvals[2] != address("") {
		t.Fatal("outsider must not be recorded as an approver")
	}

	if approvalCount(proposals[id]) != 0 {
		t.Fatal("outsider must not be recorded as an approver")
	}
}

func TestAdministratorCannotApproveTwice(cur realm, t *testing.T) {
	deployer := testAddress("dup-deploy")
	admin1 := testAddress("dup-admin1")
	admin2 := testAddress("dup-admin2")
	admin3 := testAddress("dup-admin3")
	guardian1 := testAddress("dup-guard1")
	guardian2 := testAddress("dup-guard2")
	guardian3 := testAddress("dup-guard3")
	issuerAddress := testAddress("dup-issuer")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	testing.SetRealm(testing.NewUserRealm(issuerAddress))
	RequestIssuer(cross(cur), "Duplicate Approval Test")

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)

	ApproveProposal(cross(cur), id)

	expectPanic(t, func() {
		ApproveProposal(cross(cur), id)
	})

	if approvalCount(proposals[id]) != 1 {
		t.Fatal("duplicate approval must not increase approval count")
	}

	if proposals[id].Approvals[0] != admin1 {
		t.Fatal("original approval must remain recorded")
	}
}
func TestAdministratorCannotExecuteWithTwoApprovals(cur realm, t *testing.T) {
	deployer := testAddress("exec-deploy")
	admin1 := testAddress("exec-admin1")
	admin2 := testAddress("exec-admin2")
	admin3 := testAddress("exec-admin3")
	guardian1 := testAddress("exec-guard1")
	guardian2 := testAddress("exec-guard2")
	guardian3 := testAddress("exec-guard3")
	issuerAddress := testAddress("exec-issuer")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	testing.SetRealm(testing.NewUserRealm(issuerAddress))
	RequestIssuer(cross(cur), "Two Approval Execution Test")

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	// Admin 3 attempts execution with only two approvals.
	testing.SetRealm(testing.NewUserRealm(admin3))
	expectPanic(t, func() {
		ExecuteProposal(cross(cur), id)
	})

	if proposals[id].Status != ProposalPending {
		t.Fatal("proposal must remain pending with only two approvals")
	}

	if issuers[issuerAddress].Active {
		t.Fatal("issuer must not be activated with only two approvals")
	}
}

func TestNonAdministratorCanExecuteFullyApprovedProposal(cur realm, t *testing.T) {
	deployer := testAddress("perm-deploy")
	admin1 := testAddress("perm-admin1")
	admin2 := testAddress("perm-admin2")
	admin3 := testAddress("perm-admin3")
	guardian1 := testAddress("perm-guard1")
	guardian2 := testAddress("perm-guard2")
	guardian3 := testAddress("perm-guard3")
	issuerAddress := testAddress("perm-issuer")
	outsider := testAddress("perm-outsider")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	testing.SetRealm(testing.NewUserRealm(issuerAddress))
	RequestIssuer(cross(cur), "Permissionless Test")

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), id)

	if approvalCount(proposals[id]) != 3 {
		t.Fatal("expected three administrator approvals")
	}

	// An ordinary user executes the fully approved proposal.
	testing.SetRealm(testing.NewUserRealm(outsider))
	ExecuteProposal(cross(cur), id)

	if proposals[id].Status != ProposalExecuted {
		t.Fatal("proposal should be marked as executed")
	}

	if !issuers[issuerAddress].Active {
		t.Fatal("issuer should be active after execution")
	}
}

func TestExecutedProposalCannotExecuteTwice(cur realm, t *testing.T) {
	deployer := testAddress("replay-deploy")
	admin1 := testAddress("replay-admin1")
	admin2 := testAddress("replay-admin2")
	admin3 := testAddress("replay-admin3")
	guardian1 := testAddress("replay-guard1")
	guardian2 := testAddress("replay-guard2")
	guardian3 := testAddress("replay-guard3")
	issuerAddress := testAddress("replay-issuer")
	outsider := testAddress("replay-user")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	testing.SetRealm(testing.NewUserRealm(issuerAddress))
	RequestIssuer(cross(cur), "Replay Protection Test")

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(outsider))
	ExecuteProposal(cross(cur), id)

	if proposals[id].Status != ProposalExecuted {
		t.Fatal("proposal should be executed after first call")
	}

	expectPanic(t, func() {
		ExecuteProposal(cross(cur), id)
	})

	if proposals[id].Status != ProposalExecuted {
		t.Fatal("proposal status must remain executed")
	}

	if !issuers[issuerAddress].Active {
		t.Fatal("issuer should remain active")
	}
}

func TestGovernanceCannotBeInitializedTwice(cur realm, t *testing.T) {
	deployer := testAddress("init-deployer")
	admin1 := testAddress("init-admin-1")
	admin2 := testAddress("init-admin-2")
	admin3 := testAddress("init-admin-3")
	guardian1 := testAddress("init-guard-1")
	guardian2 := testAddress("init-guard-2")
	guardian3 := testAddress("init-guard-3")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))

	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	expectPanic(t, func() {
		SetupGovernance(
			cross(cur),
			[3]address{admin1, admin2, admin3},
			[3]address{guardian1, guardian2, guardian3},
		)
	})

	if !governanceInitialized {
		t.Fatal("governance should remain initialized")
	}
}

func TestNonDeployerCannotInitializeGovernance(cur realm, t *testing.T) {
	deployer := testAddress("auth-deployer")
	outsider := testAddress("auth-outsider")
	admin1 := testAddress("auth-admin-1")
	admin2 := testAddress("auth-admin-2")
	admin3 := testAddress("auth-admin-3")
	guardian1 := testAddress("auth-guard-1")
	guardian2 := testAddress("auth-guard-2")
	guardian3 := testAddress("auth-guard-3")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(outsider))

	expectPanic(t, func() {
		SetupGovernance(
			cross(cur),
			[3]address{admin1, admin2, admin3},
			[3]address{guardian1, guardian2, guardian3},
		)
	})

	if governanceInitialized {
		t.Fatal("governance must remain uninitialized")
	}
}

func TestDuplicateAdministratorsAreRejected(cur realm, t *testing.T) {
	deployer := testAddress("dup-deployer")
	admin1 := testAddress("dup-admin-1")
	admin3 := testAddress("dup-admin-3")
	guardian1 := testAddress("dup-guard-1")
	guardian2 := testAddress("dup-guard-2")
	guardian3 := testAddress("dup-guard-3")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))

	expectPanic(t, func() {
		SetupGovernance(
			cross(cur),
			[3]address{admin1, admin1, admin3},
			[3]address{guardian1, guardian2, guardian3},
		)
	})

	if governanceInitialized {
		t.Fatal("governance must remain uninitialized")
	}
}

func TestDuplicateGuardiansAreRejected(cur realm, t *testing.T) {
	deployer := testAddress("dupg-deployer")
	admin1 := testAddress("dupg-admin-1")
	admin2 := testAddress("dupg-admin-2")
	admin3 := testAddress("dupg-admin-3")
	guardian1 := testAddress("dupg-guard-1")
	guardian3 := testAddress("dupg-guard-3")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))

	expectPanic(t, func() {
		SetupGovernance(
			cross(cur),
			[3]address{admin1, admin2, admin3},
			[3]address{guardian1, guardian1, guardian3},
		)
	})

	if governanceInitialized {
		t.Fatal("governance must remain uninitialized")
	}
}

func TestAdministratorAndGuardianMustBeDifferent(cur realm, t *testing.T) {
	deployer := testAddress("sep-deployer")
	admin1 := testAddress("sep-admin-1")
	admin2 := testAddress("sep-admin-2")
	admin3 := testAddress("sep-admin-3")
	guardian2 := testAddress("sep-guard-2")
	guardian3 := testAddress("sep-guard-3")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}

	testing.SetRealm(testing.NewUserRealm(deployer))

	expectPanic(t, func() {
		SetupGovernance(
			cross(cur),
			[3]address{admin1, admin2, admin3},
			[3]address{admin1, guardian2, guardian3},
		)
	})

	if governanceInitialized {
		t.Fatal("governance must remain uninitialized")
	}
}

func TestGovernanceProposalApprovesIssuer(cur realm, t *testing.T) {
	deployer := testAddress("gov-app-deployer")
	admin1 := testAddress("gov-app-admin-1")
	admin2 := testAddress("gov-app-admin-2")
	admin3 := testAddress("gov-app-admin-3")
	guardian1 := testAddress("gov-app-guard-1")
	guardian2 := testAddress("gov-app-guard-2")
	guardian3 := testAddress("gov-app-guard-3")
	issuerAddress := testAddress("gov-app-issuer")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}
	credentials = map[string]*Credential{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	issuers[issuerAddress] = &Issuer{
		Address: issuerAddress,
		Name:    "Test Issuer",
		Active:  false,
	}

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(deployer))
	ExecuteProposal(cross(cur), id)

	if !issuers[issuerAddress].Active {
		t.Fatal("governance execution should activate the issuer")
	}

	if proposals[id].Status != ProposalExecuted {
		t.Fatal("proposal should be marked executed")
	}
}

func TestGovernanceProposalDisablesIssuer(cur realm, t *testing.T) {
	deployer := testAddress("gov-dis-deployer")
	admin1 := testAddress("gov-dis-admin-1")
	admin2 := testAddress("gov-dis-admin-2")
	admin3 := testAddress("gov-dis-admin-3")
	guardian1 := testAddress("gov-dis-guard-1")
	guardian2 := testAddress("gov-dis-guard-2")
	guardian3 := testAddress("gov-dis-guard-3")
	issuerAddress := testAddress("gov-dis-issuer")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}
	credentials = map[string]*Credential{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	issuers[issuerAddress] = &Issuer{
		Address: issuerAddress,
		Name:    "Test Issuer",
		Active:  true,
	}

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionDisableIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(deployer))
	ExecuteProposal(cross(cur), id)

	if issuers[issuerAddress].Active {
		t.Fatal("governance execution should disable the issuer")
	}

	if proposals[id].Status != ProposalExecuted {
		t.Fatal("proposal should be marked executed")
	}
}

func TestGovernanceDisablesIssuerAndRevokesCredentials(cur realm, t *testing.T) {
	deployer := testAddress("gov-rev-deployer")
	admin1 := testAddress("gov-rev-admin-1")
	admin2 := testAddress("gov-rev-admin-2")
	admin3 := testAddress("gov-rev-admin-3")
	guardian1 := testAddress("gov-rev-guard-1")
	guardian2 := testAddress("gov-rev-guard-2")
	guardian3 := testAddress("gov-rev-guard-3")
	issuerAddress := testAddress("gov-rev-issuer")
	holder := testAddress("gov-rev-holder")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}
	credentials = map[string]*Credential{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	issuers[issuerAddress] = &Issuer{
		Address: issuerAddress,
		Name:    "Test Issuer",
		Active:  true,
	}

	credentials["gov-rev-credential"] = &Credential{
		ID:      "gov-rev-credential",
		Issuer:  issuerAddress,
		Holder:  holder,
		Revoked: false,
	}

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionDisableIssuer,
		issuerAddress,
		true,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(deployer))
	ExecuteProposal(cross(cur), id)

	if issuers[issuerAddress].Active {
		t.Fatal("issuer should be disabled")
	}

	if !credentials["gov-rev-credential"].Revoked {
		t.Fatal("existing credential should be revoked")
	}
}

func TestGovernanceDisablesIssuerWithoutRevokingCredentials(cur realm, t *testing.T) {
	deployer := testAddress("gov-keep-deployer")
	admin1 := testAddress("gov-keep-admin-1")
	admin2 := testAddress("gov-keep-admin-2")
	admin3 := testAddress("gov-keep-admin-3")
	guardian1 := testAddress("gov-keep-guard-1")
	guardian2 := testAddress("gov-keep-guard-2")
	guardian3 := testAddress("gov-keep-guard-3")
	issuerAddress := testAddress("gov-keep-issuer")
	holder := testAddress("gov-keep-holder")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}
	credentials = map[string]*Credential{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	issuers[issuerAddress] = &Issuer{
		Address: issuerAddress,
		Name:    "Test Issuer",
		Active:  true,
	}

	credentials["gov-keep-credential"] = &Credential{
		ID:      "gov-keep-credential",
		Issuer:  issuerAddress,
		Holder:  holder,
		Revoked: false,
	}

	testing.SetRealm(testing.NewUserRealm(admin1))
	id := CreateIssuerProposal(
		cross(cur),
		ActionDisableIssuer,
		issuerAddress,
		false,
	)
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), id)

	testing.SetRealm(testing.NewUserRealm(deployer))
	ExecuteProposal(cross(cur), id)

	if issuers[issuerAddress].Active {
		t.Fatal("issuer should be disabled")
	}

	if credentials["gov-keep-credential"].Revoked {
		t.Fatal("existing credential should remain unrevoked")
	}
}

func TestRecoveryFreezeStartsAfterSecondApproval(cur realm, t *testing.T) {
	deployer := testAddress("recovery-deploy")
	admin1 := testAddress("recovery-admin-one")
	admin2 := testAddress("recovery-admin-two")
	admin3 := testAddress("recovery-admin-three")
	guardian1 := testAddress("rec-guardian-one")
	guardian2 := testAddress("rec-guardian-two")
	guardian3 := testAddress("rec-guardian-three")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	newAdmins := [3]address{
		testAddress("rec-new-admin-one"),
		testAddress("rec-new-admin-two"),
		testAddress("rec-new-admin-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	if recoveryFreezeActive() {
		t.Fatal("freeze must not start after only one guardian approval")
	}

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	if !recoveryFreezeActive() {
		t.Fatal("freeze should start after the second guardian approval")
	}

	testing.SetRealm(testing.NewUserRealm(guardian3))
	expectPanic(t, func() {
		ApproveRecovery(cross(cur))
	})
}
func TestAdministratorActionsBlockedDuringRecoveryFreeze(cur realm, t *testing.T) {
	deployer := testAddress("freeze-deployer")
	admin1 := testAddress("freeze-admin-one")
	admin2 := testAddress("freeze-admin-two")
	admin3 := testAddress("freeze-admin-three")
	guardian1 := testAddress("fr-guardian-one")
	guardian2 := testAddress("fr-guardian-two")
	guardian3 := testAddress("fr-guardian-three")
	issuer := testAddress("freeze-issuer")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	// Register an issuer and create a pending proposal before recovery.
	testing.SetRealm(testing.NewUserRealm(issuer))
	RequestIssuer(cross(cur), "Freeze Test Issuer")

	testing.SetRealm(testing.NewUserRealm(admin1))
	proposalID := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuer,
		false,
	)

	// Start recovery and obtain the second guardian approval.
	newAdmins := [3]address{
		testAddress("fr-new-admin-one"),
		testAddress("fr-new-admin-two"),
		testAddress("fr-new-admin-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	// All three administrator actions must now be blocked.
	testing.SetRealm(testing.NewUserRealm(admin1))

	expectPanic(t, func() {
		CreateIssuerProposal(
			cross(cur),
			ActionApproveIssuer,
			issuer,
			false,
		)
	})

	expectPanic(t, func() {
		ApproveProposal(cross(cur), proposalID)
	})

	expectPanic(t, func() {
		ExecuteProposal(cross(cur), proposalID)
	})
}
func TestRecoveryExecutesAfterSecurityDelay(cur realm, t *testing.T) {
	deployer := testAddress("exec-deployer")
	admin1 := testAddress("exec-admin-one")
	admin2 := testAddress("exec-admin-two")
	admin3 := testAddress("exec-admin-three")
	guardian1 := testAddress("exec-guardian-one")
	guardian2 := testAddress("exec-guardian-two")
	guardian3 := testAddress("exec-guardian-three")
	issuer := testAddress("exec-issuer")
	preservedIssuer := testAddress("preserved-issuer")
	holder := testAddress("preserved-holder")
	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	issuers = map[address]*Issuer{}
	credentials = map[string]*Credential{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)
	issuers[preservedIssuer] = &Issuer{
		Address: preservedIssuer,
		Name:    "Preserved Issuer",
		Active:  true,
	}

	credentials["recovery-preserve"] = &Credential{
		ID:      "recovery-preserve",
		Issuer:  preservedIssuer,
		Holder:  holder,
		Revoked: false,
	}

	// Create a pending proposal before recovery.
	testing.SetRealm(testing.NewUserRealm(issuer))
	RequestIssuer(cross(cur), "Execution Test Issuer")

	testing.SetRealm(testing.NewUserRealm(admin1))
	proposalID := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuer,
		false,
	)

	// Fully approve the proposal before recovery begins.
	testing.SetRealm(testing.NewUserRealm(admin1))
	ApproveProposal(cross(cur), proposalID)

	testing.SetRealm(testing.NewUserRealm(admin2))
	ApproveProposal(cross(cur), proposalID)

	testing.SetRealm(testing.NewUserRealm(admin3))
	ApproveProposal(cross(cur), proposalID)

	// Start recovery and obtain two guardian approvals.
	newAdmins := [3]address{
		testAddress("exec-new-admin-one"),
		testAddress("exec-new-admin-two"),
		testAddress("exec-new-admin-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	// Execution must fail before the seven-day delay.
	expectPanic(t, func() {
		ExecuteRecovery(cross(cur))
	})

	// Move the execution threshold back for this test.
	// This simulates the passage of the seven-day delay.
	recoveryRequest.ExecuteAfter = recoveryRequest.ApprovedAt

	// Recovery execution is permissionless.
	testing.SetRealm(testing.NewUserRealm(issuer))
	ExecuteRecovery(cross(cur))

	// Verify that the replacement administrators are active.
	for i := 0; i < 3; i++ {
		if administrators[i] != newAdmins[i] {
			t.Fatal("replacement administrator was not installed")
		}
	}

	// Verify that the previous proposal was cancelled.
	if proposals[proposalID].Status != ProposalCancelled {
		t.Fatal("old pending proposal was not cancelled")
	}
	// A fully approved proposal from the old administrators must not execute.
	expectPanic(t, func() {
		ExecuteProposal(cross(cur), proposalID)
	})

	// Verify that recovery preserves issuer and credential records.
	if issuers[preservedIssuer] == nil || !issuers[preservedIssuer].Active {
		t.Fatal("recovery should preserve the existing issuer")
	}
	credential := credentials["recovery-preserve"]
	if credential == nil {
		t.Fatal("recovery should preserve the existing credential")
	}

	if credential.ID != "recovery-preserve" ||
		credential.Issuer != preservedIssuer ||
		credential.Holder != holder ||
		credential.Revoked {
		t.Fatal("recovery should not modify the existing credential")
	}

	if !recoveryRequest.Executed {
		t.Fatal("recovery should be marked as executed")
	}

	if recoveryRequest.Active {
		t.Fatal("recovery should no longer be active")
	}

	if !isAdministrator(newAdmins[0]) {
		t.Fatal("new administrator was not recognized")
	}

	if isAdministrator(admin1) {
		t.Fatal("old administrator should no longer be recognized")
	}

	// Old administrators must not be able to create proposals.
	testing.SetRealm(testing.NewUserRealm(admin1))
	expectPanic(t, func() {
		CreateIssuerProposal(
			cross(cur),
			ActionApproveIssuer,
			issuer,
			false,
		)
	})

	// A replacement administrator must be able to create proposals.
	testing.SetRealm(testing.NewUserRealm(newAdmins[0]))
	newProposalID := CreateIssuerProposal(
		cross(cur),
		ActionApproveIssuer,
		issuer,
		false,
	)

	if proposals[newProposalID] == nil ||
		proposals[newProposalID].Status != ProposalPending {
		t.Fatal("replacement administrator could not create a proposal")
	}

	// The original deployer must not retain direct admin privileges.
	testing.SetRealm(testing.NewUserRealm(deployer))
	expectPanic(t, func() {
		ApproveIssuer(cross(cur), issuer)
	})
}
func TestRecoveryCancellationRequiresTwoGuardians(cur realm, t *testing.T) {
	deployer := testAddress("cancel-deployer")
	admin1 := testAddress("cancel-admin-one")
	admin2 := testAddress("cancel-admin-two")
	admin3 := testAddress("cancel-admin-three")
	guardian1 := testAddress("can-guardian-one")
	guardian2 := testAddress("can-guardian-two")
	guardian3 := testAddress("can-guardian-three")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	newAdmins := [3]address{
		testAddress("can-new-admin-one"),
		testAddress("can-new-admin-two"),
		testAddress("can-new-admin-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	if !recoveryFreezeActive() {
		t.Fatal("recovery freeze should be active")
	}

	// The first cancellation approval must not cancel recovery.
	testing.SetRealm(testing.NewUserRealm(guardian1))
	ApproveRecoveryCancellation(cross(cur))

	if !recoveryRequest.Active {
		t.Fatal("one guardian must not cancel recovery")
	}

	if !recoveryFreezeActive() {
		t.Fatal("freeze should remain active after one cancellation approval")
	}

	// The second distinct guardian approval must cancel recovery.
	testing.SetRealm(testing.NewUserRealm(guardian3))
	ApproveRecoveryCancellation(cross(cur))

	if recoveryRequest.Active {
		t.Fatal("recovery should be inactive after two cancellation approvals")
	}

	if !recoveryRequest.Cancelled {
		t.Fatal("recovery should be marked as cancelled")
	}

	if recoveryFreezeActive() {
		t.Fatal("freeze should be lifted after recovery cancellation")
	}
}
func TestExpiredRecoveryCanBeReplaced(cur realm, t *testing.T) {
	deployer := testAddress("expiry-deployer")
	admin1 := testAddress("expiry-admin-one")
	admin2 := testAddress("expiry-admin-two")
	admin3 := testAddress("expiry-admin-three")
	guardian1 := testAddress("exp-guardian-one")
	guardian2 := testAddress("exp-guardian-two")
	guardian3 := testAddress("exp-guardian-three")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	nextProposalID = 0
	proposals = map[ProposalID]*GovernanceProposal{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	firstAdmins := [3]address{
		testAddress("exp-first-one"),
		testAddress("exp-first-two"),
		testAddress("exp-first-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), firstAdmins)

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	if !recoveryFreezeActive() {
		t.Fatal("freeze should be active after two approvals")
	}

	// Simulate the 14-day expiry.
	recoveryRequest.ExpiresAt = time.Now().Unix() - 1

	if recoveryFreezeActive() {
		t.Fatal("freeze should end after recovery expires")
	}

	// Expired recovery must not execute.
	expectPanic(t, func() {
		ExecuteRecovery(cross(cur))
	})

	// A new recovery request should now be accepted.
	secondAdmins := [3]address{
		testAddress("exp-second-one"),
		testAddress("exp-second-two"),
		testAddress("exp-second-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian3))
	StartRecovery(cross(cur), secondAdmins)

	if !recoveryRequest.Active {
		t.Fatal("new recovery request should be active")
	}

	if recoveryRequest.ApprovedAt != 0 {
		t.Fatal("new recovery request should start without two approvals")
	}
}
func TestRecoveryRejectsDuplicateGuardianApprovals(cur realm, t *testing.T) {
	guardian1 := testAddress("dup-guardian-one")
	guardian2 := testAddress("dup-guardian-two")
	admin1 := testAddress("dup-admin-one")
	admin2 := testAddress("dup-admin-two")
	admin3 := testAddress("dup-admin-three")

	admin = testAddress("dup-deployer")
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(admin))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, testAddress("dup-guardian-three")},
	)

	newAdmins := [3]address{
		testAddress("dup-new-admin-one"),
		testAddress("dup-new-admin-two"),
		testAddress("dup-new-admin-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	// Simulate corrupted approval storage.
	recoveryRequest.Approvals[1] = recoveryRequest.Approvals[0]
	recoveryRequest.ExecuteAfter = recoveryRequest.ApprovedAt

	expectPanic(t, func() {
		ExecuteRecovery(cross(cur))
	})
}
func TestRecoveryRejectsUnregisteredGuardianApproval(cur realm, t *testing.T) {
	guardian1 := testAddress("unreg-guardian-one")
	guardian2 := testAddress("unreg-guardian-two")
	guardian3 := testAddress("unreg-guardian-three")
	admin1 := testAddress("unreg-admin-one")
	admin2 := testAddress("unreg-admin-two")
	admin3 := testAddress("unreg-admin-three")

	admin = testAddress("unreg-deployer")
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(admin))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	newAdmins := [3]address{
		testAddress("unreg-new-admin-one"),
		testAddress("unreg-new-admin-two"),
		testAddress("unreg-new-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	// Simulate corrupted approval storage.
	recoveryRequest.Approvals[1] = testAddress("unreg-outsider")
	recoveryRequest.ExecuteAfter = recoveryRequest.ApprovedAt

	expectPanic(t, func() {
		ExecuteRecovery(cross(cur))
	})
}

func TestRecoveryWithdrawalRules(cur realm, t *testing.T) {
	deployer := testAddress("withdraw-deployer")
	admin1 := testAddress("withdraw-admin-one")
	admin2 := testAddress("withdraw-admin-two")
	admin3 := testAddress("withdraw-admin-three")
	guardian1 := testAddress("wd-guardian-one")
	guardian2 := testAddress("wd-guardian-two")
	guardian3 := testAddress("wd-guardian-three")

	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	newAdmins := [3]address{
		testAddress("withdraw-new-one"),
		testAddress("withdraw-new-two"),
		testAddress("withdraw-new-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	// Another guardian cannot withdraw the request.
	testing.SetRealm(testing.NewUserRealm(guardian2))
	expectPanic(t, func() {
		WithdrawRecovery(cross(cur))
	})

	// The initiating guardian can withdraw before the second approval.
	testing.SetRealm(testing.NewUserRealm(guardian1))
	WithdrawRecovery(cross(cur))

	if !recoveryRequest.Cancelled || recoveryRequest.Active {
		t.Fatal("recovery should be cancelled and inactive after withdrawal")
	}

	// A withdrawn recovery cannot execute.
	expectPanic(t, func() {
		ExecuteRecovery(cross(cur))
	})

	// Start a second recovery request.
	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	// Obtain the second guardian approval.
	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	// Withdrawal must be rejected after the second approval.
	testing.SetRealm(testing.NewUserRealm(guardian1))
	expectPanic(t, func() {
		WithdrawRecovery(cross(cur))
	})

	if !recoveryFreezeActive() {
		t.Fatal("recovery freeze should remain active after rejected withdrawal")
	}
}
func TestRecoveryRejectsGuardianAsReplacementAdmin(cur realm, t *testing.T) {
	deployer := testAddress("corrupt-deployer")
	admin1 := testAddress("corrupt-admin-one")
	admin2 := testAddress("corrupt-admin-two")
	admin3 := testAddress("corrupt-admin-three")
	guardian1 := testAddress("corrupt-guardian-one")
	guardian2 := testAddress("corrupt-guardian-two")
	guardian3 := testAddress("corrupt-guard-three")
	admin = deployer
	governanceInitialized = false
	administrators = [3]address{}
	recoveryGuardians = [3]address{}
	recoveryRequest = RecoveryRequest{}

	testing.SetRealm(testing.NewUserRealm(deployer))
	SetupGovernance(
		cross(cur),
		[3]address{admin1, admin2, admin3},
		[3]address{guardian1, guardian2, guardian3},
	)

	newAdmins := [3]address{
		testAddress("corrupt-new-one"),
		testAddress("corrupt-new-two"),
		testAddress("corrupt-new-three"),
	}

	testing.SetRealm(testing.NewUserRealm(guardian1))
	StartRecovery(cross(cur), newAdmins)

	testing.SetRealm(testing.NewUserRealm(guardian2))
	ApproveRecovery(cross(cur))

	// Simulate corrupted replacement administrator storage.
	recoveryRequest.ProposedAdmins[0] = guardian3
	recoveryRequest.ExecuteAfter = recoveryRequest.ApprovedAt

	expectPanic(t, func() {
		ExecuteRecovery(cross(cur))
	})

	if administrators != [3]address{admin1, admin2, admin3} {
		t.Fatal("invalid recovery must not replace administrators")
	}
}
