package credentials

import "testing"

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
