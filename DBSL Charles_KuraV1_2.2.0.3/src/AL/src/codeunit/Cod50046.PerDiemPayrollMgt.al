codeunit 50650 "Per Diem Payroll Mgt."
{
    Permissions = tabledata payments = rimd,
                  tabledata "Imprest Lines" = rimd,
                  tabledata "Assignment Matrix-X" = rimd,
                  tabledata "Director Ledger Entry" = rimd,
                  tabledata "Project Members" = rm,
                  tabledata "PV Lines" = r;

    var
        PerDiemSetup: Record "Per Diem Setup";
        SetupRead: Boolean;
        InPayrollErr: Label 'Imprest %1 has already been paid through payroll period %2 and cannot be posted.', Comment = '%1 = imprest no., %2 = period';
        TravelAfterPayDateErr: Label 'The travel date %1 of imprest %2 is on or after the pay date %3. It is paid in this payroll and cannot be posted as an early payment.', Comment = '%1 = travel date, %2 = imprest no., %3 = pay date';
        NoOpenPeriodErr: Label 'There is no open payroll period.';
        PayDateMissingErr: Label 'Pay Date must be filled in on payroll period %1.', Comment = '%1 = period';
        PostConfirmQst: Label 'Post per diem imprest %1 as an early payment?', Comment = '%1 = imprest no.';
        PerDiemSurrenderErr: Label 'Imprest %1 is paid through payroll and cannot be surrendered.', Comment = '%1 = imprest no.';
        NoRateErr: Label 'No resource cost is set up for work type %1.', Comment = '%1 = work type';
        NotDirectorAppErr: Label 'Per diem application %1 does not belong to board member %2.', Comment = '%1 = application no., %2 = director no.';
        NotStaffPerDiemErr: Label 'Imprest %1 is paid through payroll. A Salary Advance can only be raised for an imprest that is not paid through payroll.', Comment = '%1 = imprest no.';
        NotStaffImprestErr: Label 'Imprest %1 is not for an employee.', Comment = '%1 = imprest no.';
        SAMemoPurposeTxt: Label 'Per diem %1 %2', Locked = true;
        NotSAMemoErr: Label '%1 is neither a Salary Advance Memo nor a staff per diem imprest.', Comment = '%1 = document no.';
        MemoUsedErr: Label '%1 is already attached to Salary Advance %2.', Comment = '%1 = memo or imprest no., %2 = salary advance no.';
        PerDiemNotReleasedErr: Label 'Per diem imprest %1 must be approved (Released) before it can be attached to a Salary Advance.', Comment = '%1 = imprest no.';
        PerDiemNoAmountErr: Label 'Per diem imprest %1 has no amount.', Comment = '%1 = imprest no.';
        AdvanceNotPerDiemErr: Label 'Salary Advance %1 is not attached to a staff per diem imprest.', Comment = '%1 = salary advance no.';
        RecoveryMonthMissingErr: Label 'Enter the Recovery Start Month on Salary Advance %1 first.', Comment = '%1 = salary advance no.';
        AdvanceNotPaidErr: Label 'Salary Advance %1 has not been paid yet. Post its payment voucher first.', Comment = '%1 = salary advance no.';
        RecoveryCreatedMsg: Label 'Recovery deductions for Salary Advance %1 are in payroll period(s): %2. Months whose payroll period is not open yet are added by the Payroll Run.', Comment = '%1 = salary advance no., %2 = periods';
        NoOpenRecoveryPeriodMsg: Label 'No open payroll period falls in the recovery months of Salary Advance %1 yet. The Payroll Run adds the deductions when those periods are open.', Comment = '%1 = salary advance no.';
        RecoveryCodeSameAsTaxErr: Label 'The Payroll Deduction Code on Salary Advance %1 is the same as the per diem tax deduction %2. Use the paid-in-advance code (for example PD-REC).', Comment = '%1 = salary advance no., %2 = deduction code';

    procedure GetSetup()
    begin
        if SetupRead then
            exit;
        if not PerDiemSetup.Get() then begin
            PerDiemSetup.Init();
            PerDiemSetup.Insert();
        end;
        SetupRead := true;
    end;

    procedure RestoreFullEntitlement(var ProjectMember: Record "Project Members")
    begin
        if ProjectMember.Type <> ProjectMember.Type::Person then
            exit;
        if ProjectMember."Full Entitlement" <> 0 then
            ProjectMember.Entitlement := ProjectMember."Full Entitlement";
    end;

    procedure ApplyAccommodation(var ProjectMember: Record "Project Members")
    begin
        if ProjectMember.Type <> ProjectMember.Type::Person then
            exit;
        GetSetup();
        ProjectMember."Full Entitlement" := ProjectMember.Entitlement;
        if ProjectMember."Accommodation Provided" then
            ProjectMember.Entitlement := Round(ProjectMember."Full Entitlement" * PerDiemSetup."Accommodation %" / 100, 1);
    end;

    procedure RecalculateMemoMembers(ImprestMemo: Record "Imprest Memo")
    var
        ProjectMember: Record "Project Members";
    begin
        ProjectMember.Reset();
        ProjectMember.SetRange("Imprest Memo No.", ImprestMemo."No.");
        ProjectMember.SetRange(Type, ProjectMember.Type::Person);
        if ProjectMember.FindSet(true) then
            repeat
                ProjectMember."Accommodation Provided" := ImprestMemo."Accommodation Provided";
                if ProjectMember."Time Period" <> 0 then
                    ProjectMember.Validate("Time Period");
                ProjectMember.Modify(true);
            until ProjectMember.Next() = 0;
    end;

    procedure CreateCompanionImprest(PerDiemImprest: Record payments; NoSeriesCode: Code[20]; var CompanionImprest: Record payments)
    var
        NoSeries: Codeunit "No. Series";
    begin
        CompanionImprest := PerDiemImprest;
        CompanionImprest."No." := NoSeries.GetNextNo(NoSeriesCode, Today, true);
        CompanionImprest."Per Diem through Payroll" := false;
        CompanionImprest."Accommodation Provided" := false;
        CompanionImprest."PD No. of Days" := 0;
        CompanionImprest.Insert(true);
    end;

    procedure RemoveEmptyCompanionImprest(CompanionImprest: Record payments)
    var
        ImprestLine: Record "Imprest Lines";
        Companion: Record payments;
    begin
        ImprestLine.Reset();
        ImprestLine.SetRange(No, CompanionImprest."No.");
        if not ImprestLine.IsEmpty() then
            exit;
        if Companion.Get(CompanionImprest."No.") then
            Companion.Delete();
    end;

    procedure CheckNotPerDiemForSurrender(ImprestNo: Code[20])
    var
        Imprest: Record payments;
    begin
        if ImprestNo = '' then
            exit;
        if Imprest.Get(ImprestNo) then
            if Imprest."Per Diem through Payroll" then
                Error(PerDiemSurrenderErr, ImprestNo);
    end;

    local procedure GetOpenPeriod(IsDirector: Boolean; var PeriodStart: Date; var PayDate: Date)
    var
        PayrollPeriod: Record "Payroll PeriodX";
        DirectorPayrollPeriod: Record "Director Payroll Period";
    begin
        if IsDirector then begin
            DirectorPayrollPeriod.Reset();
            DirectorPayrollPeriod.SetRange(Closed, false);
            if not DirectorPayrollPeriod.FindFirst() then
                Error(NoOpenPeriodErr);
            if DirectorPayrollPeriod."Pay Date" = 0D then
                Error(PayDateMissingErr, DirectorPayrollPeriod."Starting Date");
            PeriodStart := DirectorPayrollPeriod."Starting Date";
            PayDate := DirectorPayrollPeriod."Pay Date";
            exit;
        end;
        PayrollPeriod.Reset();
        PayrollPeriod.SetRange(Closed, false);
        if not PayrollPeriod.FindFirst() then
            Error(NoOpenPeriodErr);
        if PayrollPeriod."Pay Date" = 0D then
            Error(PayDateMissingErr, PayrollPeriod."Starting Date");
        PeriodStart := PayrollPeriod."Starting Date";
        PayDate := PayrollPeriod."Pay Date";
    end;

    procedure PostEarlyPerDiem(var Imprest: Record payments)
    var
        CMSetup: Record "Cash Management Setup";
        GenJnLine: Record "Gen. Journal Line";
        PeriodStart: Date;
        PayDate: Date;
    begin
        if not Confirm(PostConfirmQst, false, Imprest."No.") then
            exit;
        Imprest.TestField(Status, Imprest.Status::Released);
        Imprest.TestField(Posted, false);
        if Imprest."PD Payroll Period" <> 0D then
            Error(InPayrollErr, Imprest."No.", Imprest."PD Payroll Period");
        GetOpenPeriod(Imprest."Account Type" = Imprest."Account Type"::Vendor, PeriodStart, PayDate);
        if Imprest."Travel Date" >= PayDate then
            Error(TravelAfterPayDateErr, Imprest."Travel Date", Imprest."No.", PayDate);

        GetSetup();
        PerDiemSetup.TestField("Per Diem Clearing Account");
        Imprest.TestField("Account No.");
        Imprest.TestField("Paying Bank Account");
        Imprest.TestField(Payee);
        Imprest.TestField("Pay Mode");
        Imprest.TestField("Posting Date");
        if Imprest."Pay Mode" = 'CHEQUE' then begin
            Imprest.TestField("Cheque No");
            Imprest.TestField("Cheque Date");
        end;
        Imprest.CalcFields("Imprest Amount", ConvertedAmount);
        Imprest.TestField("Imprest Amount");

        CMSetup.Get();
        CMSetup.TestField("IMPREST Journal Batch Name");
        CMSetup.TestField("Imprest Journal Template");
        GenJnLine.Reset();
        GenJnLine.SetRange("Journal Template Name", CMSetup."Imprest Journal Template");
        GenJnLine.SetRange("Journal Batch Name", CMSetup."IMPREST Journal Batch Name");
        GenJnLine.DeleteAll();

        GenJnLine.Init();
        GenJnLine."Journal Template Name" := CMSetup."Imprest Journal Template";
        GenJnLine."Journal Batch Name" := CMSetup."IMPREST Journal Batch Name";
        GenJnLine."Line No." := 1000;
        GenJnLine."Account Type" := GenJnLine."Account Type"::"Bank Account";
        GenJnLine."Account No." := Imprest."Paying Bank Account";
        GenJnLine."Posting Date" := Imprest."Posting Date";
        GenJnLine."Document No." := Imprest."No.";
        GenJnLine."External Document No." := Imprest."Cheque No";
        GenJnLine.Description := CopyStr('Per diem ' + Imprest."No." + ' ' + Imprest.Payee, 1, MaxStrLen(GenJnLine.Description));
        GenJnLine."Currency Code" := '';
        GenJnLine.Amount := -Imprest.ConvertedAmount;
        GenJnLine.Validate(Amount);
        GenJnLine."Bal. Account Type" := GenJnLine."Bal. Account Type"::"G/L Account";
        GenJnLine."Bal. Account No." := PerDiemSetup."Per Diem Clearing Account";
        GenJnLine.Validate("Bal. Account No.");
        GenJnLine."Shortcut Dimension 1 Code" := Imprest."Shortcut Dimension 1 Code";
        GenJnLine.Validate("Shortcut Dimension 1 Code");
        GenJnLine."Shortcut Dimension 2 Code" := Imprest."Shortcut Dimension 2 Code";
        GenJnLine.Validate("Shortcut Dimension 2 Code");
        GenJnLine."Dimension Set ID" := Imprest."Dimension Set ID";
        GenJnLine.Validate("Dimension Set ID");
        GenJnLine.Insert();
        Codeunit.Run(Codeunit::"Gen. Jnl.-Post", GenJnLine);

        Imprest.Posted := true;
        Imprest."Posted By" := CopyStr(UserId(), 1, MaxStrLen(Imprest."Posted By"));
        Imprest."Posted Date" := Today;
        Imprest."Time Posted" := Time;
        Imprest.Surrendered := true;
        Imprest."PD Paid Early" := true;
        ReverseCommitment(Imprest);
        Imprest.Modify();
    end;

    procedure ProcessEmployeePerDiems(EmployeeNo: Code[20]; PeriodStart: Date)
    var
        Employee: Record Employee;
        Imprest: Record payments;
        TempImprest: Record payments temporary;
        AssignmentMatrix: Record "Assignment Matrix-X";
        TaxAmount: Decimal;
    begin
        GetSetup();
        if (PerDiemSetup."PD Non-Taxable Earning" = '') or (PerDiemSetup."PD Tax Deduction" = '') then
            exit;
        if not Employee.Get(EmployeeNo) then
            exit;

        // Remove the per diem lines of an earlier run of this period, so a re-run never duplicates.
        AssignmentMatrix.Reset();
        AssignmentMatrix.SetRange("Employee No", EmployeeNo);
        AssignmentMatrix.SetRange("Payroll Period", PeriodStart);
        AssignmentMatrix.SetFilter(Code, '%1|%2|%3|%4',
            PerDiemSetup."PD Non-Taxable Earning",
            CodeOrDefault(PerDiemSetup."PD Taxable Earning"),
            PerDiemSetup."PD Tax Deduction",
            CodeOrDefault(PerDiemSetup."PD Advance Deduction"));
        AssignmentMatrix.SetFilter("Reference No", '<>%1', '');
        AssignmentMatrix.DeleteAll();

        // Every approved staff per diem that is not yet in a closed payroll is paid in this payroll,
        // whatever its travel date. Travel on or after the pay date is advanced this way; HR records
        // it on a Salary Advance with the recovery month.
        // Per diems in an earlier (closed) payroll are never picked up again.
        Imprest.Reset();
        Imprest.SetRange("Payment Type", Imprest."Payment Type"::Imprest);
        Imprest.SetRange("Per Diem through Payroll", true);
        Imprest.SetRange("Account Type", Imprest."Account Type"::Employee);
        Imprest.SetRange("Account No.", EmployeeNo);
        Imprest.SetRange(Status, Imprest.Status::Released);
        Imprest.SetRange("Archive Document", false);
        Imprest.SetFilter("PD Payroll Period", '%1|%2..', 0D, PeriodStart);
        if Imprest.FindSet() then
            repeat
                if CanPayInPeriod(Imprest, PeriodStart) then begin
                    TempImprest := Imprest;
                    TempImprest.Insert();
                end;
            until Imprest.Next() = 0;

        if TempImprest.FindSet() then
            repeat
                Imprest.Get(TempImprest."No.");
                Imprest.CalcFields("Imprest Amount");
                Imprest.CalcFields(ConvertedAmount);
                if Imprest."Imprest Amount" > 0 then begin
                    // Placed in a later payroll by an earlier run: take it out of that payroll.
                    if Imprest."PD Payroll Period" > PeriodStart then
                        RemoveImprestLines(EmployeeNo, Imprest."PD Payroll Period", Imprest."No.");
                    TaxAmount := CalcPerDiemTax(Imprest."Imprest Amount", Imprest."PD No. of Days");
                    InsertAssignmentLine(Employee, AssignmentMatrix.Type::Payment, PerDiemSetup."PD Non-Taxable Earning", PeriodStart, Imprest."No.", Imprest.ConvertedAmount);
                    InsertAssignmentLine(Employee, AssignmentMatrix.Type::Deduction, PerDiemSetup."PD Tax Deduction", PeriodStart, Imprest."No.", TaxAmount);
                    if Imprest."PD Paid Early" then begin
                        // Paid by the bank before the pay date: take it back in full.
                        PerDiemSetup.TestField("PD Advance Deduction");
                        InsertAssignmentLine(Employee, AssignmentMatrix.Type::Deduction, PerDiemSetup."PD Advance Deduction", PeriodStart, Imprest."No.", Imprest.ConvertedAmount);
                    end;
                    Imprest."PD Payroll Period" := PeriodStart;
                    ReverseCommitment(Imprest);
                    Imprest.Modify();
                end;
            until TempImprest.Next() = 0;

        RecoverPerDiemAdvances(Employee, PeriodStart);
    end;

    // Mileage claims marked "Mileage through Payroll" are paid once, as the Mileage Earning
    procedure ProcessEmployeeMileage(EmployeeNo: Code[20]; PeriodStart: Date)
    var
        Employee: Record Employee;
        MileageClaim: Record payments;
        PaidClaim: Record payments;
        AssignmentMatrix: Record "Assignment Matrix-X";
    begin
        GetSetup();
        if PerDiemSetup."Mileage Earning" = '' then
            exit;
        if not Employee.Get(EmployeeNo) then
            exit;

        // Remove mileage lines of an earlier run of this period, so a re-run never duplicates
        AssignmentMatrix.SetRange("Employee No", EmployeeNo);
        AssignmentMatrix.SetRange("Payroll Period", PeriodStart);
        AssignmentMatrix.SetRange(Code, PerDiemSetup."Mileage Earning");
        AssignmentMatrix.SetFilter("Reference No", '<>%1', '');
        AssignmentMatrix.SetRange(Closed, false);
        AssignmentMatrix.DeleteAll();

        MileageClaim.SetRange("Payment Type", MileageClaim."Payment Type"::"Staff Claim");
        MileageClaim.SetRange("Mileage Claim", true);
        MileageClaim.SetRange("Mileage through Payroll", true);
        MileageClaim.SetRange("Account No.", EmployeeNo);
        MileageClaim.SetRange(Status, MileageClaim.Status::Closed);
        MileageClaim.SetFilter("PD Payroll Period", '%1|%2', 0D, PeriodStart);
        if MileageClaim.FindSet() then
            repeat
                MileageClaim.CalcFields("Total Amount");
                if MileageClaim."Total Amount" > 0 then begin
                    InsertAssignmentLine(Employee, AssignmentMatrix.Type::Payment, PerDiemSetup."Mileage Earning", PeriodStart, MileageClaim."No.", MileageClaim."Total Amount");
                    PaidClaim.Get(MileageClaim."No.");
                    PaidClaim."PD Payroll Period" := PeriodStart;
                    PaidClaim.Modify();
                end;
            until MileageClaim.Next() = 0;
    end;

    local procedure CanPayInPeriod(Imprest: Record payments; PeriodStart: Date): Boolean
    var
        PayrollPeriod: Record "Payroll PeriodX";
    begin
        if Imprest."PD Payroll Period" <= PeriodStart then
            exit(true);
        // Stamped with a later payroll: it can move back only while that payroll is still open.
        if PayrollPeriod.Get(Imprest."PD Payroll Period") then
            exit(not PayrollPeriod.Closed);
        exit(true);
    end;

    local procedure RemoveImprestLines(EmployeeNo: Code[20]; PeriodStart: Date; ImprestNo: Code[20])
    var
        AssignmentMatrix: Record "Assignment Matrix-X";
    begin
        AssignmentMatrix.Reset();
        AssignmentMatrix.SetRange("Employee No", EmployeeNo);
        AssignmentMatrix.SetRange("Payroll Period", PeriodStart);
        AssignmentMatrix.SetRange("Reference No", ImprestNo);
        AssignmentMatrix.SetRange(Closed, false);
        AssignmentMatrix.DeleteAll();
    end;

    local procedure RecoverPerDiemAdvances(Employee: Record Employee; PeriodStart: Date)
    var
        SalaryAdvance: Record payments;
        Imprest: Record payments;
    begin
        // Paid-out Salary Advances attached to a per diem are recovered from the recovery
        // month HR entered on the Salary Advance, one installment per month.
        SalaryAdvance.Reset();
        SalaryAdvance.SetRange("Payment Type", SalaryAdvance."Payment Type"::"Salary Advance");
        SalaryAdvance.SetRange("Account Type", SalaryAdvance."Account Type"::Employee);
        SalaryAdvance.SetRange("Account No.", Employee."No.");
        SalaryAdvance.SetFilter("Salary Advance Memo No", '<>%1', '');
        SalaryAdvance.SetFilter("Recovery Start Month", '<>%1', 0D);
        if SalaryAdvance.FindSet() then
            repeat
                if FindPerDiemForAdvance(SalaryAdvance, Imprest) and IsAdvancePaidOut(SalaryAdvance) then
                    AddAdvanceRecoveryLine(Employee, SalaryAdvance, PeriodStart);
            until SalaryAdvance.Next() = 0;
    end;

    local procedure AddAdvanceRecoveryLine(Employee: Record Employee; SalaryAdvance: Record payments; PeriodStart: Date): Boolean
    var
        AssignmentMatrix: Record "Assignment Matrix-X";
        RecoveryCode: Code[20];
        AdvanceAmount: Decimal;
        Installment: Decimal;
        Months: Decimal;
        FirstMonth: Date;
        LastMonth: Date;
        ThisMonth: Date;
    begin
        // Installment due in PeriodStart, from the Recovery Start Month for "No of months deducted" months.
        GetSetup();
        Months := Round(SalaryAdvance."No of months deducted", 1, '>');
        if Months < 1 then
            Months := 1;
        ThisMonth := CalcDate('<-CM>', PeriodStart);
        FirstMonth := CalcDate('<-CM>', SalaryAdvance."Recovery Start Month");
        LastMonth := CalcDate('<' + Format(Months - 1, 0, 9) + 'M>', FirstMonth);
        if (ThisMonth < FirstMonth) or (ThisMonth > LastMonth) then
            exit(false);
        AdvanceAmount := SalaryAdvance."Amount Approved";
        if AdvanceAmount = 0 then
            AdvanceAmount := SalaryAdvance."Salary Advance";
        Installment := Round(AdvanceAmount / Months, 0.01);
        if ThisMonth = LastMonth then
            Installment := AdvanceAmount - Installment * (Months - 1);
        RecoveryCode := SalaryAdvance."Payroll Deduction Code";
        if RecoveryCode = '' then
            RecoveryCode := PerDiemSetup."PD Advance Deduction";
        if RecoveryCode = '' then
            PerDiemSetup.TestField("PD Advance Deduction");
        if RecoveryCode = PerDiemSetup."PD Tax Deduction" then
            Error(RecoveryCodeSameAsTaxErr, SalaryAdvance."No.", RecoveryCode);
        InsertAssignmentLine(Employee, AssignmentMatrix.Type::Deduction, RecoveryCode, PeriodStart, SalaryAdvance."No.", Installment);
        exit(true);
    end;

    procedure IsAdvancePaidOut(SalaryAdvance: Record payments): Boolean
    var
        PaymentVoucher: Record payments;
        PVLine: Record "PV Lines";
    begin
        // Paid out = the Salary Advance itself was posted, or its payment voucher was posted.
        if SalaryAdvance.Posted then
            exit(true);
        PaymentVoucher.Reset();
        PaymentVoucher.SetRange("Payment Type", PaymentVoucher."Payment Type"::"Payment Voucher");
        PaymentVoucher.SetRange("Applies- To Doc No.", SalaryAdvance."No.");
        PaymentVoucher.SetRange(Posted, true);
        if not PaymentVoucher.IsEmpty() then
            exit(true);
        PVLine.Reset();
        PVLine.SetRange("S/Advance No", SalaryAdvance."No.");
        if PVLine.FindSet() then
            repeat
                if PaymentVoucher.Get(PVLine.No) then
                    if PaymentVoucher.Posted then
                        exit(true);
            until PVLine.Next() = 0;
        exit(false);
    end;

    procedure CreateAdvanceRecoveryLines(var SalaryAdvance: Record payments; ShowResult: Boolean; MarkPosted: Boolean)
    var
        Imprest: Record payments;
        Employee: Record Employee;
        PayrollPeriod: Record "Payroll PeriodX";
        PeriodList: Text;
    begin
        // Puts the recovery deduction(s) of a paid-out per diem Salary Advance into every open
        // payroll period in its recovery months; MarkPosted also moves it to Posted Salary Advances.
        if SalaryAdvance."Payment Type" <> SalaryAdvance."Payment Type"::"Salary Advance" then
            exit;
        if not FindPerDiemForAdvance(SalaryAdvance, Imprest) then begin
            if ShowResult then
                Error(AdvanceNotPerDiemErr, SalaryAdvance."No.");
            exit;
        end;
        if SalaryAdvance."Recovery Start Month" = 0D then begin
            if ShowResult then
                Error(RecoveryMonthMissingErr, SalaryAdvance."No.");
            exit;
        end;
        if not IsAdvancePaidOut(SalaryAdvance) then begin
            if ShowResult then
                Error(AdvanceNotPaidErr, SalaryAdvance."No.");
            exit;
        end;
        if not Employee.Get(SalaryAdvance."Account No.") then
            exit;

        if MarkPosted and not SalaryAdvance.Posted then begin
            SalaryAdvance.Posted := true;
            SalaryAdvance."Posted By" := CopyStr(UserId(), 1, MaxStrLen(SalaryAdvance."Posted By"));
            SalaryAdvance."Posted Date" := Today;
            SalaryAdvance.Modify();
        end;

        PayrollPeriod.Reset();
        PayrollPeriod.SetRange(Closed, false);
        PayrollPeriod.SetFilter("Starting Date", '%1..', CalcDate('<-CM>', SalaryAdvance."Recovery Start Month"));
        if PayrollPeriod.FindSet() then
            repeat
                if AddAdvanceRecoveryLine(Employee, SalaryAdvance, PayrollPeriod."Starting Date") then begin
                    if PeriodList <> '' then
                        PeriodList += ', ';
                    PeriodList += Format(PayrollPeriod."Starting Date", 0, '<Month Text,3> <Year4>');
                end;
            until PayrollPeriod.Next() = 0;

        if ShowResult then
            if PeriodList <> '' then
                Message(RecoveryCreatedMsg, SalaryAdvance."No.", PeriodList)
            else
                Message(NoOpenRecoveryPeriodMsg, SalaryAdvance."No.");
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Gen. Jnl.-Post Line", 'OnAfterPostGenJnlLine', '', false, false)]
    local procedure CreateRecoveryOnAdvancePayment(var GenJournalLine: Record "Gen. Journal Line")
    var
        Document: Record payments;
        SalaryAdvance: Record payments;
        PVLine: Record "PV Lines";
    begin
        // When a Salary Advance (or the payment voucher created from it) is posted,
        // put its recovery deductions into the payroll straight away.
        if GenJournalLine."Document No." = '' then
            exit;
        if not Document.Get(GenJournalLine."Document No.") then
            exit;
        case Document."Payment Type" of
            Document."Payment Type"::"Salary Advance":
                // Posted from the Salary Advance itself: its posting code marks it posted.
                CreateAdvanceRecoveryLines(Document, false, false);
            Document."Payment Type"::"Payment Voucher":
                begin
                    if Document."Applies- To Doc No." <> '' then
                        if SalaryAdvance.Get(Document."Applies- To Doc No.") then
                            CreateAdvanceRecoveryLines(SalaryAdvance, false, true);
                    PVLine.Reset();
                    PVLine.SetRange(No, Document."No.");
                    PVLine.SetFilter("S/Advance No", '<>%1&<>%2', '', Document."Applies- To Doc No.");
                    if PVLine.FindSet() then
                        repeat
                            if SalaryAdvance.Get(PVLine."S/Advance No") then
                                CreateAdvanceRecoveryLines(SalaryAdvance, false, true);
                        until PVLine.Next() = 0;
                end;
        end;
    end;

    local procedure FindPerDiemForAdvance(SalaryAdvance: Record payments; var Imprest: Record payments): Boolean
    var
        DocNo: Code[20];
    begin
        DocNo := CopyStr(SalaryAdvance."Salary Advance Memo No", 1, MaxStrLen(DocNo));
        if not Imprest.Get(DocNo) then
            exit(false);
        // Older advances point to a Salary Advance Memo that refers to the per diem.
        if Imprest."Payment Type" = Imprest."Payment Type"::"Salary Advance Memo" then
            if not Imprest.Get(Imprest."Reference No.") then
                exit(false);
        // Advances are now raised for imprests NOT paid through payroll (Paul, 29 Oct); older
        // ones point to per diems paid through payroll. Both are recovered the same way.
        exit(Imprest."Payment Type" = Imprest."Payment Type"::Imprest);
    end;

    procedure CalcPerDiemTax(TotalAmount: Decimal; NoOfDays: Decimal): Decimal
    var
        TaxFreeAmount: Decimal;
    begin
        GetSetup();
        if NoOfDays <= 0 then
            exit(0);
        TaxFreeAmount := Round(PerDiemSetup."Daily Tax-Free Limit" * NoOfDays, 1);
        if TotalAmount <= TaxFreeAmount then
            exit(0);
        PerDiemSetup.TestField("PD Tax %");
        exit(Round((TotalAmount - TaxFreeAmount) * PerDiemSetup."PD Tax %" / 100, 1));
    end;

    local procedure CodeOrDefault(EDCode: Code[20]): Code[20]
    begin
        if EDCode = '' then
            exit(PerDiemSetup."PD Non-Taxable Earning");
        exit(EDCode);
    end;

    procedure FillSalaryAdvanceFromMemo(var SalaryAdvance: Record payments)
    var
        Source: Record payments;
    begin
        if SalaryAdvance."Salary Advance Memo No" = '' then
            exit;
        Source.Get(CopyStr(SalaryAdvance."Salary Advance Memo No", 1, MaxStrLen(Source."No.")));
        case Source."Payment Type" of
            Source."Payment Type"::Imprest:
                FillSalaryAdvanceFromPerDiem(SalaryAdvance, Source);
            Source."Payment Type"::"Salary Advance Memo":
                FillSalaryAdvanceFromSAMemo(SalaryAdvance, Source);
            else
                Error(NotSAMemoErr, Source."No.");
        end;
    end;

    local procedure FillSalaryAdvanceFromPerDiem(var SalaryAdvance: Record payments; Imprest: Record payments)
    var
        Employee: Record Employee;
    begin
        // HR picks the approved imprest; everything except the recovery month is filled in.
        // Only imprests NOT paid through payroll (Paul, 29 Oct): one paid through payroll is
        // already paid in the payroll, so an advance on it would pay it twice.
        // Was: if (not Imprest."Per Diem through Payroll") or (...) then Error(NotStaffPerDiemErr, ...)
        if Imprest."Per Diem through Payroll" then
            Error(NotStaffPerDiemErr, Imprest."No.");
        if Imprest."Account Type" <> Imprest."Account Type"::Employee then
            Error(NotStaffImprestErr, Imprest."No.");
        if Imprest.Status <> Imprest.Status::Released then
            Error(PerDiemNotReleasedErr, Imprest."No.");
        CheckNotAttachedElsewhere(SalaryAdvance, Imprest."No.");
        // A memo raised for this per diem by the earlier version may already carry an advance.
        if Imprest."PD Salary Adv. Memo No." <> '' then
            CheckNotAttachedElsewhere(SalaryAdvance, Imprest."PD Salary Adv. Memo No.");
        Imprest.CalcFields("Imprest Amount");
        Imprest.CalcFields(ConvertedAmount);
        if Imprest.ConvertedAmount <= 0 then
            Error(PerDiemNoAmountErr, Imprest."No.");

        GetSetup();
        SalaryAdvance."Account Type" := SalaryAdvance."Account Type"::Employee;
        SalaryAdvance.Validate("Account No.", Imprest."Account No.");
        SalaryAdvance."Account Name" := Imprest."Account Name";
        if Employee.Get(Imprest."Account No.") then
            SalaryAdvance."Date of Joining" := Employee."Employment Date";
        SalaryAdvance.Validate("Salary Advance", Imprest.ConvertedAmount);
        SalaryAdvance.Validate("No of months deducted", 1);
        SalaryAdvance."Amount Approved" := Imprest.ConvertedAmount;
        SalaryAdvance.Purpose := CopyStr(StrSubstNo(SAMemoPurposeTxt, Imprest."No.", Imprest.Purpose), 1, MaxStrLen(SalaryAdvance.Purpose));
        SalaryAdvance."Travel Date" := Imprest."Travel Date";
        SalaryAdvance."Payroll Deduction Code" := PerDiemSetup."PD Advance Deduction";
        SalaryAdvance."Paying Bank Account" := Imprest."Paying Bank Account";
        SalaryAdvance."Pay Mode" := Imprest."Pay Mode";
        SalaryAdvance."Shortcut Dimension 1 Code" := Imprest."Shortcut Dimension 1 Code";
        SalaryAdvance."Shortcut Dimension 2 Code" := Imprest."Shortcut Dimension 2 Code";
        SalaryAdvance."Dimension Set ID" := Imprest."Dimension Set ID";
        // "Recovery Start Month" is entered by HR.
    end;

    local procedure FillSalaryAdvanceFromSAMemo(var SalaryAdvance: Record payments; SAMemo: Record payments)
    var
        Imprest: Record payments;
        Employee: Record Employee;
    begin
        SAMemo.TestField(Status, SAMemo.Status::Released);
        CheckNotAttachedElsewhere(SalaryAdvance, SAMemo."No.");
        if SAMemo."Reference No." <> '' then
            CheckNotAttachedElsewhere(SalaryAdvance, SAMemo."Reference No.");

        GetSetup();
        SalaryAdvance."Account Type" := SalaryAdvance."Account Type"::Employee;
        SalaryAdvance.Validate("Account No.", SAMemo."Account No.");
        SalaryAdvance."Account Name" := SAMemo."Account Name";
        SalaryAdvance."Date of Joining" := SAMemo."Date of Joining";
        if Employee.Get(SAMemo."Account No.") then
            SalaryAdvance."Date of Joining" := Employee."Employment Date";
        SalaryAdvance.Validate("Salary Advance", SAMemo."Salary Advance");
        if SAMemo."No of months deducted" <> 0 then
            SalaryAdvance.Validate("No of months deducted", SAMemo."No of months deducted")
        else
            SalaryAdvance.Validate("No of months deducted", 1);
        SalaryAdvance."Amount Approved" := SAMemo."Salary Advance";
        SalaryAdvance.Purpose := SAMemo.Purpose;
        SalaryAdvance."Recovery Start Month" := SAMemo."Recovery Start Month";
        SalaryAdvance."Payroll Deduction Code" := PerDiemSetup."PD Advance Deduction";
        SalaryAdvance."Travel Date" := SAMemo."Travel Date";
        if Imprest.Get(SAMemo."Reference No.") then begin
            SalaryAdvance."Paying Bank Account" := Imprest."Paying Bank Account";
            SalaryAdvance."Pay Mode" := Imprest."Pay Mode";
            SalaryAdvance."Shortcut Dimension 2 Code" := Imprest."Shortcut Dimension 2 Code";
        end;
    end;

    local procedure CheckNotAttachedElsewhere(SalaryAdvance: Record payments; DocNo: Code[20])
    var
        OtherAdvance: Record payments;
    begin
        OtherAdvance.Reset();
        OtherAdvance.SetRange("Payment Type", OtherAdvance."Payment Type"::"Salary Advance");
        OtherAdvance.SetRange("Salary Advance Memo No", DocNo);
        OtherAdvance.SetFilter("No.", '<>%1', SalaryAdvance."No.");
        if OtherAdvance.FindFirst() then
            Error(MemoUsedErr, DocNo, OtherAdvance."No.");
    end;

    local procedure SplitAmount(TotalAmount: Decimal; NoOfDays: Decimal; var NonTaxableAmount: Decimal; var TaxableAmount: Decimal)
    begin
        NonTaxableAmount := TotalAmount;
        if NoOfDays > 0 then
            if TotalAmount > Round(PerDiemSetup."Daily Tax-Free Limit" * NoOfDays, 1) then
                NonTaxableAmount := Round(PerDiemSetup."Daily Tax-Free Limit" * NoOfDays, 1);
        TaxableAmount := TotalAmount - NonTaxableAmount;
    end;

    local procedure InsertAssignmentLine(Employee: Record Employee; LineType: Integer; EDCode: Code[20]; PeriodStart: Date; ImprestNo: Code[20]; LineAmount: Decimal)
    var
        AssignmentMatrix: Record "Assignment Matrix-X";
    begin
        if LineAmount = 0 then
            exit;
        AssignmentMatrix.Reset();
        AssignmentMatrix.SetRange("Employee No", Employee."No.");
        AssignmentMatrix.SetRange(Type, LineType);
        AssignmentMatrix.SetRange(Code, EDCode);
        AssignmentMatrix.SetRange("Payroll Period", PeriodStart);
        AssignmentMatrix.SetRange("Reference No", ImprestNo);
        AssignmentMatrix.DeleteAll();
        AssignmentMatrix.Reset();
        AssignmentMatrix.Init();
        AssignmentMatrix."Employee No" := Employee."No.";
        AssignmentMatrix.Type := LineType;
        AssignmentMatrix.Code := EDCode;
        AssignmentMatrix.Validate(Code);
        AssignmentMatrix."Payroll Period" := PeriodStart;
        AssignmentMatrix.Validate("Payroll Period");
        AssignmentMatrix."Reference No" := ImprestNo;
        AssignmentMatrix.Description := CopyStr(AssignmentMatrix.Description + ' ' + ImprestNo, 1, MaxStrLen(AssignmentMatrix.Description));
        AssignmentMatrix."Department Code" := Employee."Global Dimension 1 Code";
        AssignmentMatrix."Profit Centre" := Employee."Global Dimension 2 Code";
        AssignmentMatrix."Posting Group Filter" := Employee."Posting Group";
        AssignmentMatrix."Salary Pointer" := Employee."Salary Scale";
        AssignmentMatrix."Pay Mode" := Employee."Payroll Pay Mode";
        AssignmentMatrix.Validate(Amount, LineAmount);
        // One-off line: never carried into the next payroll when this period is closed.
        AssignmentMatrix."Next Period Entry" := false;
        AssignmentMatrix."Opening Balance" := 0;
        AssignmentMatrix."Closing Balance" := 0;
        AssignmentMatrix.Insert();
    end;

    procedure ProcessDirectorPerDiemEarnings(DirectorNo: Code[20]; PeriodStart: Date)
    var
        Imprest: Record payments;
        TempImprest: Record payments temporary;
        DirectorLedgerEntry: Record "Director Ledger Entry";
        NonTaxableAmount: Decimal;
        TaxableAmount: Decimal;
        NonTaxableTotal: Decimal;
        TaxableTotal: Decimal;
    begin
        GetSetup();
        if (PerDiemSetup."Dir. PD Non-Taxable Earning" = '') or (PerDiemSetup."Dir. PD Taxable Earning" = '') then
            exit;

        Imprest.Reset();
        Imprest.SetRange("Payment Type", Imprest."Payment Type"::Imprest);
        Imprest.SetRange("Per Diem through Payroll", true);
        Imprest.SetRange("Account Type", Imprest."Account Type"::Vendor);
        Imprest.SetRange("Account No.", DirectorNo);
        Imprest.SetRange(Status, Imprest.Status::Released);
        Imprest.SetRange("Archive Document", false);
        Imprest.SetFilter("PD Payroll Period", '%1|%2', 0D, PeriodStart);
        if Imprest.FindSet() then
            repeat
                TempImprest := Imprest;
                TempImprest.Insert();
            until Imprest.Next() = 0;

        if TempImprest.FindSet() then
            repeat
                Imprest.Get(TempImprest."No.");
                Imprest.CalcFields("Imprest Amount");
                if Imprest."Imprest Amount" > 0 then begin
                    SplitAmount(Imprest."Imprest Amount", Imprest."PD No. of Days", NonTaxableAmount, TaxableAmount);
                    NonTaxableTotal += NonTaxableAmount;
                    TaxableTotal += TaxableAmount;
                    Imprest."PD Payroll Period" := PeriodStart;
                    ReverseCommitment(Imprest);
                    Imprest.Modify();
                end;
            until TempImprest.Next() = 0;

        SetDirectorLine(DirectorNo, DirectorLedgerEntry.Type::Payment, PerDiemSetup."Dir. PD Non-Taxable Earning", PeriodStart, NonTaxableTotal);
        SetDirectorLine(DirectorNo, DirectorLedgerEntry.Type::Payment, PerDiemSetup."Dir. PD Taxable Earning", PeriodStart, TaxableTotal);
    end;

    procedure ProcessDirectorPerDiemDeductions(DirectorNo: Code[20]; PeriodStart: Date)
    var
        Imprest: Record payments;
        DirectorLedgerEntry: Record "Director Ledger Entry";
        AdvanceTotal: Decimal;
    begin
        GetSetup();
        if PerDiemSetup."Dir. PD Advance Deduction" = '' then
            exit;
        Imprest.Reset();
        Imprest.SetRange("Payment Type", Imprest."Payment Type"::Imprest);
        Imprest.SetRange("Per Diem through Payroll", true);
        Imprest.SetRange("Account Type", Imprest."Account Type"::Vendor);
        Imprest.SetRange("Account No.", DirectorNo);
        Imprest.SetRange(Status, Imprest.Status::Released);
        Imprest.SetRange("PD Paid Early", true);
        Imprest.SetRange("PD Payroll Period", PeriodStart);
        if Imprest.FindSet() then
            repeat
                Imprest.CalcFields("Imprest Amount");
                AdvanceTotal += Imprest."Imprest Amount";
            until Imprest.Next() = 0;
        SetDirectorLine(DirectorNo, DirectorLedgerEntry.Type::Deduction, PerDiemSetup."Dir. PD Advance Deduction", PeriodStart, AdvanceTotal);
    end;

    local procedure SetDirectorLine(DirectorNo: Code[20]; LineType: Integer; EDCode: Code[20]; PeriodStart: Date; LineAmount: Decimal)
    var
        DirectorLedgerEntry: Record "Director Ledger Entry";
    begin
        DirectorLedgerEntry.Reset();
        DirectorLedgerEntry.SetRange("Director No", DirectorNo);
        DirectorLedgerEntry.SetRange(Type, LineType);
        DirectorLedgerEntry.SetRange(Code, EDCode);
        DirectorLedgerEntry.SetRange("Payroll Period", PeriodStart);
        DirectorLedgerEntry.DeleteAll();
        if LineAmount = 0 then
            exit;
        DirectorLedgerEntry.Init();
        DirectorLedgerEntry."Director No" := DirectorNo;
        DirectorLedgerEntry."Payroll Period" := PeriodStart;
        DirectorLedgerEntry.Validate("Director No");
        DirectorLedgerEntry.Type := LineType;
        DirectorLedgerEntry.Code := EDCode;
        DirectorLedgerEntry.Validate(Code);
        DirectorLedgerEntry."Payroll Period" := PeriodStart;
        DirectorLedgerEntry.Validate("Payroll Period");
        if DirectorLedgerEntry.Type = DirectorLedgerEntry.Type::Deduction then
            DirectorLedgerEntry.Amount := -Abs(LineAmount)
        else
            DirectorLedgerEntry.Amount := Abs(LineAmount);
        DirectorLedgerEntry.Validate(Amount);
        DirectorLedgerEntry.Insert();
    end;

    procedure ReverseCommitment(var Imprest: Record payments)
    var
        ImprestLine: Record "Imprest Lines";
        CustomFunction: Codeunit "Custom Function";
        CommitmentType: Enum "Commitment Type";
        CommitmentDocType: Enum "Commitment Document Type";
    begin
        if Imprest."PD Commitment Reversed" then
            exit;
        ImprestLine.Reset();
        ImprestLine.SetRange(No, Imprest."No.");
        if ImprestLine.FindSet() then
            repeat
                CustomFunction.FnCommitAmount(-ImprestLine.Amount, "Gen. Journal Account Type"::"G/L Account", ImprestLine."Account No.", CustomFunction.GetBudgetYear(Imprest.Date), Imprest."No.", CommitmentDocType::Payment, Imprest."Shortcut Dimension 1 Code", Imprest."Shortcut Dimension 2 Code", Imprest."Shortcut Dimension 3 Code", Imprest.Date, CommitmentType::Reversal, CopyStr('Per diem paid ' + ImprestLine.Purpose, 1, 250));
            until ImprestLine.Next() = 0;
        Imprest."PD Commitment Reversed" := true;
    end;

    local procedure CommitImprest(var Imprest: Record payments)
    var
        ImprestLine: Record "Imprest Lines";
        CustomFunction: Codeunit "Custom Function";
        CommitmentType: Enum "Commitment Type";
        CommitmentDocType: Enum "Commitment Document Type";
    begin
        ImprestLine.Reset();
        ImprestLine.SetRange(No, Imprest."No.");
        if ImprestLine.FindSet() then
            repeat
                CustomFunction.FnCommitAmount(ImprestLine.Amount, "Gen. Journal Account Type"::"G/L Account", ImprestLine."Account No.", CustomFunction.GetBudgetYear(Imprest.Date), Imprest."No.", CommitmentDocType::Payment, Imprest."Shortcut Dimension 1 Code", Imprest."Shortcut Dimension 2 Code", Imprest."Shortcut Dimension 3 Code", Imprest.Date, CommitmentType::Committed, CopyStr('Per diem ' + ImprestLine.Purpose, 1, 250));
            until ImprestLine.Next() = 0;
        Imprest."PD Commitment Reversed" := false;
    end;

    procedure SaveDirectorApplication(DirectorNo: Code[20]; ApplicationNo: Code[20]; Purpose: Text; Destination: Text; TravelDate: Date; NoOfDays: Decimal; Accommodation: Boolean): Code[20]
    var
        Vendor: Record Vendor;
        Imprest: Record payments;
        ImprestLine: Record "Imprest Lines";
        ResourceCost: Record "Resource Cost";
        FullAmount: Decimal;
        LineAmount: Decimal;
    begin
        GetSetup();
        PerDiemSetup.TestField("Director Per Diem Work Type");
        PerDiemSetup.TestField("Director Per Diem G/L Account");
        Vendor.Get(DirectorNo);
        if not ResourceCost.Get(ResourceCost.Type::All, '', PerDiemSetup."Director Per Diem Work Type") then
            Error(NoRateErr, PerDiemSetup."Director Per Diem Work Type");

        if ApplicationNo = '' then begin
            Imprest.Init();
            Imprest."No." := '';
            Imprest."Payment Type" := Imprest."Payment Type"::Imprest;
            Imprest."Document Type" := Imprest."Document Type"::Imprest;
            Imprest.Date := Today;
            Imprest.Insert(true);
        end else begin
            Imprest.Get(ApplicationNo);
            if (Imprest."Account No." <> DirectorNo) or (not Imprest."Per Diem through Payroll") then
                Error(NotDirectorAppErr, ApplicationNo, DirectorNo);
            Imprest.TestField(Status, Imprest.Status::Open);
        end;

        FullAmount := Round(ResourceCost."Direct Unit Cost" * NoOfDays, 1);
        LineAmount := FullAmount;
        if Accommodation then
            LineAmount := Round(FullAmount * PerDiemSetup."Accommodation %" / 100, 1);

        Imprest."Account Type" := Imprest."Account Type"::Vendor;
        Imprest."Account No." := DirectorNo;
        Imprest."Account Name" := CopyStr(Vendor.Name, 1, MaxStrLen(Imprest."Account Name"));
        Imprest.Payee := CopyStr(Vendor.Name, 1, MaxStrLen(Imprest.Payee));
        Imprest."Travel Date" := TravelDate;
        Imprest."Payment Narration" := CopyStr(Purpose, 1, MaxStrLen(Imprest."Payment Narration"));
        Imprest.Purpose := CopyStr(Purpose, 1, MaxStrLen(Imprest.Purpose));
        Imprest.Description := CopyStr(Purpose, 1, MaxStrLen(Imprest.Description));
        Imprest."Destination Narration" := CopyStr(Destination, 1, MaxStrLen(Imprest."Destination Narration"));
        Imprest."Shortcut Dimension 1 Code" := Vendor."Global Dimension 1 Code";
        Imprest."Shortcut Dimension 2 Code" := Vendor."Global Dimension 2 Code";
        Imprest."Created By" := CopyStr(DirectorNo, 1, MaxStrLen(Imprest."Created By"));
        Imprest."Per Diem through Payroll" := true;
        Imprest."Accommodation Provided" := Accommodation;
        Imprest."PD No. of Days" := NoOfDays;
        Imprest.Modify();

        ImprestLine.Reset();
        ImprestLine.SetRange(No, Imprest."No.");
        ImprestLine.DeleteAll();

        ImprestLine.Init();
        ImprestLine.No := Imprest."No.";
        ImprestLine."Line No" := 1000;
        ImprestLine."Account Type" := ImprestLine."Account Type"::"G/L Account";
        ImprestLine."Account No." := PerDiemSetup."Director Per Diem G/L Account";
        ImprestLine.Validate("Account No.");
        ImprestLine.Purpose := CopyStr(Purpose, 1, MaxStrLen(ImprestLine.Purpose));
        ImprestLine."Daily Rate" := ResourceCost."Direct Unit Cost";
        ImprestLine."No. of Days" := NoOfDays;
        ImprestLine.Amount := LineAmount;
        ImprestLine.Validate(Amount);
        ImprestLine."Employee No" := DirectorNo;
        ImprestLine.Insert();

        exit(Imprest."No.");
    end;

    procedure SubmitDirectorApplication(DirectorNo: Code[20]; ApplicationNo: Code[20]): Boolean
    var
        Imprest: Record payments;
        CustomApprovals: Codeunit "Custom Approvals Codeunit";
        VarVariant: Variant;
    begin
        Imprest.Get(ApplicationNo);
        if (Imprest."Account No." <> DirectorNo) or (not Imprest."Per Diem through Payroll") then
            Error(NotDirectorAppErr, ApplicationNo, DirectorNo);
        Imprest.TestField(Status, Imprest.Status::Open);
        VarVariant := Imprest;
        if not CustomApprovals.CheckApprovalsWorkflowEnabled(VarVariant) then
            exit(false);
        CommitImprest(Imprest);
        Imprest.Modify();
        VarVariant := Imprest;
        CustomApprovals.OnSendDocForApproval(VarVariant);
        exit(true);
    end;

    procedure CancelDirectorApplication(DirectorNo: Code[20]; ApplicationNo: Code[20])
    var
        Imprest: Record payments;
        CustomApprovals: Codeunit "Custom Approvals Codeunit";
        VarVariant: Variant;
    begin
        Imprest.Get(ApplicationNo);
        if (Imprest."Account No." <> DirectorNo) or (not Imprest."Per Diem through Payroll") then
            Error(NotDirectorAppErr, ApplicationNo, DirectorNo);
        Imprest.TestField(Status, Imprest.Status::"Pending Approval");
        VarVariant := Imprest;
        CustomApprovals.OnCancelDocApprovalRequest(VarVariant);
        Imprest.Get(ApplicationNo);
        ReverseCommitment(Imprest);
        Imprest.Modify();
    end;

    procedure GetDirectorApplications(DirectorNo: Code[20]): Text
    var
        Imprest: Record payments;
        JArray: JsonArray;
        JObject: JsonObject;
        Result: Text;
    begin
        Imprest.Reset();
        Imprest.SetRange("Payment Type", Imprest."Payment Type"::Imprest);
        Imprest.SetRange("Per Diem through Payroll", true);
        Imprest.SetRange("Account Type", Imprest."Account Type"::Vendor);
        Imprest.SetRange("Account No.", DirectorNo);
        if Imprest.FindSet() then
            repeat
                Imprest.CalcFields("Imprest Amount");
                Clear(JObject);
                JObject.Add('no', Imprest."No.");
                JObject.Add('date', Format(Imprest.Date, 0, 9));
                JObject.Add('travelDate', Format(Imprest."Travel Date", 0, 9));
                JObject.Add('purpose', Imprest."Payment Narration");
                JObject.Add('destination', Imprest."Destination Narration");
                JObject.Add('noOfDays', Imprest."PD No. of Days");
                JObject.Add('accommodation', Imprest."Accommodation Provided");
                JObject.Add('amount', Imprest."Imprest Amount");
                JObject.Add('status', Format(Imprest.Status));
                JObject.Add('paidEarly', Imprest."PD Paid Early");
                JObject.Add('payrollPeriod', Format(Imprest."PD Payroll Period", 0, 9));
                JArray.Add(JObject);
            until Imprest.Next() = 0;
        JArray.WriteTo(Result);
        exit(Result);
    end;
}
