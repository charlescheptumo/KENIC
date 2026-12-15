report 89043 "KENIC Payslip"
{
    // One page per employee, laid out like the KENIC payslip:
    // earnings, gross, deductions before tax, taxable pay, PAYE, deductions after tax, net pay.
    Caption = 'KENIC Payslip';
    ApplicationArea = All;
    UsageCategory = ReportsAndAnalysis;
    DefaultLayout = RDLC;
    RDLCLayout = './Layouts/KENIC Payslip.rdlc';
    PreviewMode = PrintLayout;

    dataset
    {
        dataitem(Employee; Employee)
        {
            RequestFilterFields = "Pay Period Filter", "No.";

            column(EmployeeNo; "No.") { }
            column(CompanyName; CompanyInfo.Name) { }
            column(CompanyPicture; CompanyInfo.Picture) { }
            column(CompanyStamp; CompanyInfo.Stamp) { }
            column(CompanySignature; CompanyInfo.Signature) { }
            column(PeriodTitle; PeriodTitle) { }
            column(EmpName; EmpName) { }
            column(JobTitle; "Job Title") { }
            column(DeptRegion; DeptRegion) { }
            column(PayMode; Format("Pay Mode")) { }
            column(BankName; "Bank Name") { }
            column(BankBranch; "Bank Branch") { }
            column(BankAcc; "Bank Account Number") { }
            column(IDNo; "ID Number") { }
            column(PIN; "P.I.N") { }
            column(SHIF; "N.H.I.F No") { }
            column(NSSFNo; NSSF) { }
            column(PrintedTxt; PrintedTxt) { }

            dataitem(SlipLine; Integer)
            {
                DataItemTableView = sorting(Number);

                column(LineNo; Number) { }
                column(LineText; LineTexts[Number]) { }
                column(LineAmount; LineAmounts[Number]) { }
                // B = bold, I = indented, R = rule above amount, L = rule above whole line
                column(LineStyle; LineStyles[Number]) { }

                trigger OnPreDataItem()
                begin
                    SetRange(Number, 1, LineCount);
                end;
            }

            trigger OnAfterGetRecord()
            var
                Matrix: Record "Assignment Matrix-X";
                RespCenter: Record "Responsibility Center";
            begin
                Matrix.SetRange("Payroll Period", PeriodStart);
                Matrix.SetRange("Employee No", "No.");
                if Matrix.IsEmpty() then
                    CurrReport.Skip();

                // Logo, stamp and signature are sent once; the layout reads them from the first row
                if SlipCount > 0 then begin
                    Clear(CompanyInfo.Picture);
                    Clear(CompanyInfo.Stamp);
                    Clear(CompanyInfo.Signature);
                end;
                SlipCount += 1;

                EmpName := "First Name";
                if "Middle Name" <> '' then
                    EmpName += ' ' + "Middle Name";
                if "Last Name" <> '' then
                    EmpName += ' ' + "Last Name";
                DeptRegion := "Department Code";
                if RespCenter.Get("Department Code") then
                    DeptRegion := RespCenter.Name;
                if "Region Name" <> '' then
                    DeptRegion := DeptRegion + ' / ' + "Region Name";

                BuildLines();
            end;
        }
    }

    trigger OnPreReport()
    begin
        if Employee.GetFilter("Pay Period Filter") = '' then
            Error(NoPeriodErr);
        PeriodStart := Employee.GetRangeMin("Pay Period Filter");
        PeriodTitle := StrSubstNo(TitleTxt, Format(PeriodStart, 0, '<Month Text>, <Year4>'));
        PrintedTxt := StrSubstNo(CreatedLbl, Format(Today, 0, '<Day,2>/<Month,2>/<Year,2>'));

        CompanyInfo.Get();
        CompanyInfo.CalcFields(Picture, Stamp, Signature);
        if PerDiemSetup.Get() then;
    end;

    local procedure BuildLines()
    var
        Matrix: Record "Assignment Matrix-X";
        Earning: Record EarningsX;
        PerDiemTotal: Decimal;
        PerDiemTaxable: Decimal;
        PerDiemGiven: Decimal;
        PerDiemRefs: List of [Code[50]];
        GrossPay: Decimal;
        GrossTaxable: Decimal;
        BeforeTaxTotal: Decimal;
        AfterTaxTotal: Decimal;
        PAYEAmount: Decimal;
        ReliefTotal: Decimal;
        TaxablePay: Decimal;
        HasPAYE: Boolean;
    begin
        Clear(LineTexts);
        Clear(LineAmounts);
        Clear(LineStyles);
        LineCount := 0;

        // Earnings: basic pay first, then the rest (all per diem in one line)
        Matrix.SetRange("Payroll Period", PeriodStart);
        Matrix.SetRange("Employee No", Employee."No.");
        Matrix.SetRange(Type, Matrix.Type::Payment);
        Matrix.SetFilter(Amount, '<>%1', 0);
        Matrix.SetRange("Basic Salary Code", true);
        if Matrix.FindSet() then
            repeat
                if IsNormalEarning(Matrix.Code, Earning) then begin
                    AddLine(Matrix.Description, Matrix.Amount, 'B');
                    GrossPay += Matrix.Amount;
                    if Earning.Taxable then
                        GrossTaxable += Matrix.Amount;
                end;
            until Matrix.Next() = 0;

        Matrix.SetRange("Basic Salary Code", false);
        if Matrix.FindSet() then
            repeat
                if IsNormalEarning(Matrix.Code, Earning) then begin
                    if Earning.Taxable then
                        GrossTaxable += Matrix.Amount;
                    if not Earning."Non-Cash Benefit" then begin
                        GrossPay += Matrix.Amount;
                        if IsPerDiemEarning(Matrix) then begin
                            if PerDiemTotal = 0 then
                                AddRow('', '', 'P');
                            PerDiemTotal += Matrix.Amount;
                            if Earning.Taxable then
                                PerDiemTaxable += Matrix.Amount;
                            if (Matrix."Reference No" <> '') and not PerDiemRefs.Contains(Matrix."Reference No") then
                                PerDiemRefs.Add(Matrix."Reference No");
                        end else
                            AddLine(Matrix.Description, Matrix.Amount, 'I');
                    end;
                end;
            until Matrix.Next() = 0;

        if PerDiemTotal <> 0 then
            SetPerDiemLine(PerDiemTotal, PerDiemTaxable, PerDiemRefs);

        AddLine(GrossPayLbl, GrossPay, 'B');
        AddLine(GrossTaxableLbl, GrossTaxable, 'I');

        // Deductions before tax (tax deductible), and the PAYE line
        AddHeading(BeforeTaxLbl, 'BG');
        Matrix.Reset();
        Matrix.SetRange("Payroll Period", PeriodStart);
        Matrix.SetRange("Employee No", Employee."No.");
        Matrix.SetFilter(Type, '%1|%2', Matrix.Type::Deduction, Matrix.Type::Loan);
        Matrix.SetRange("Non-Cash Benefit", false);
        Matrix.SetRange("Is Personal Insurance", false);
        Matrix.SetFilter(Amount, '<>%1', 0);
        if Matrix.FindSet() then
            repeat
                if Matrix.Paye then begin
                    HasPAYE := true;
                    PAYEAmount += Abs(Matrix.Amount);
                    TaxablePay := Matrix."Taxable amount";
                end else
                    if IsTaxDeductible(Matrix) then begin
                        AddLine(Matrix.Description, -Abs(Matrix.Amount), 'I');
                        BeforeTaxTotal += Abs(Matrix.Amount);
                    end;
            until Matrix.Next() = 0;
        AddLine(TotalBeforeTaxLbl, -BeforeTaxTotal, 'B');

        // Tax
        if not HasPAYE then
            TaxablePay := GrossTaxable - BeforeTaxTotal;
        ReliefTotal := CalcReliefs();
        AddLine(TaxablePayLbl, TaxablePay, 'BG');
        AddLine(IncomeTaxLbl, -(PAYEAmount + ReliefTotal), 'I');
        if ReliefTotal <> 0 then begin
            AddHeading(ReliefsLbl, '');
            AddReliefLines();
        end;
        AddLine(PAYELbl, -PAYEAmount, 'B');

        // Deductions after tax
        AddLine(GrossAfterTaxLbl, GrossPay - BeforeTaxTotal - PAYEAmount, 'GR');
        AddHeading(AfterTaxLbl, 'B');
        if Matrix.FindSet() then
            repeat
                if (not Matrix.Paye) and (not IsTaxDeductible(Matrix)) then begin
                    if IsPerDiemRecovery(Matrix) then
                        PerDiemGiven += Abs(Matrix.Amount)
                    else
                        AddLine(Matrix.Description, -Abs(Matrix.Amount), 'I');
                    AfterTaxTotal += Abs(Matrix.Amount);
                end;
            until Matrix.Next() = 0;
        if PerDiemGiven <> 0 then
            AddLine(PerDiemGivenLbl, -PerDiemGiven, 'I');
        AddLine(TotalAfterTaxLbl, -AfterTaxTotal, 'B');

        AddLine(NetPayLbl, GrossPay - BeforeTaxTotal - PAYEAmount - AfterTaxTotal, 'BGL');
    end;

    // One per diem line: total days of all requests, and the part above the daily tax-free limit
    local procedure SetPerDiemLine(Total: Decimal; TaxablePart: Decimal; Refs: List of [Code[50]])
    var
        Imprest: Record payments;
        Ref: Code[50];
        Days: Decimal;
        Effective: Decimal;
        i: Integer;
    begin
        foreach Ref in Refs do
            if Imprest.Get(CopyStr(Ref, 1, MaxStrLen(Imprest."No."))) then
                Days += Imprest."PD No. of Days";
        Effective := TaxablePart;
        if Effective = 0 then
            Effective := Total - Round(PerDiemSetup."Daily Tax-Free Limit" * Days, 1);
        if Effective < 0 then
            Effective := 0;

        for i := 1 to LineCount do
            if LineStyles[i] = 'P' then begin
                LineTexts[i] := CopyStr(StrSubstNo(PerDiemLbl, Format(Days), FormatAmount(Effective)), 1, MaxStrLen(LineTexts[i]));
                LineAmounts[i] := CopyStr(FormatAmount(Total), 1, MaxStrLen(LineAmounts[i]));
                LineStyles[i] := 'I';
            end;
    end;

    local procedure CalcReliefs(): Decimal
    var
        Matrix: Record "Assignment Matrix-X";
        Total: Decimal;
    begin
        Matrix.SetRange("Payroll Period", PeriodStart);
        Matrix.SetRange("Employee No", Employee."No.");
        Matrix.SetRange(Type, Matrix.Type::Payment);
        Matrix.SetFilter(Amount, '<>%1', 0);
        if Matrix.FindSet() then
            repeat
                if IsRelief(Matrix.Code) then
                    Total += Abs(Matrix.Amount);
            until Matrix.Next() = 0;
        exit(Total);
    end;

    local procedure AddReliefLines()
    var
        Matrix: Record "Assignment Matrix-X";
    begin
        Matrix.SetRange("Payroll Period", PeriodStart);
        Matrix.SetRange("Employee No", Employee."No.");
        Matrix.SetRange(Type, Matrix.Type::Payment);
        Matrix.SetFilter(Amount, '<>%1', 0);
        if Matrix.FindSet() then
            repeat
                if IsRelief(Matrix.Code) then
                    AddLine(Matrix.Description, Abs(Matrix.Amount), 'I');
            until Matrix.Next() = 0;
    end;

    local procedure IsNormalEarning(EarningCode: Code[20]; var Earning: Record EarningsX): Boolean
    begin
        if not Earning.Get(EarningCode) then
            exit(false);
        exit(Earning."Earning Type" = Earning."Earning Type"::"Normal Earning");
    end;

    local procedure IsRelief(EarningCode: Code[20]): Boolean
    var
        Earning: Record EarningsX;
    begin
        if not Earning.Get(EarningCode) then
            exit(false);
        exit(Earning."Earning Type" in [Earning."Earning Type"::"Tax Relief", Earning."Earning Type"::"Insurance Relief", Earning."Earning Type"::"PWD Relief"]);
    end;

    local procedure IsPerDiemEarning(Matrix: Record "Assignment Matrix-X"): Boolean
    begin
        if (Matrix.Code <> '') and
           ((Matrix.Code = PerDiemSetup."PD Non-Taxable Earning") or (Matrix.Code = PerDiemSetup."PD Taxable Earning"))
        then
            exit(true);
        exit(StrPos(UpperCase(Matrix.Description), 'PER DIEM') > 0);
    end;

    // Advances already paid out show as one "Perdiem given" line; per diem tax keeps its own line
    local procedure IsPerDiemRecovery(Matrix: Record "Assignment Matrix-X"): Boolean
    begin
        if (Matrix.Code <> '') and (Matrix.Code = PerDiemSetup."PD Tax Deduction") then
            exit(false);
        if (Matrix.Code <> '') and (Matrix.Code = PerDiemSetup."PD Advance Deduction") then
            exit(true);
        exit(StrPos(UpperCase(Matrix.Description), 'PER DIEM') > 0);
    end;

    local procedure IsTaxDeductible(Matrix: Record "Assignment Matrix-X"): Boolean
    var
        Deduction: Record DeductionsX;
    begin
        if Matrix."Tax Deductible" then
            exit(true);
        if Deduction.Get(Matrix.Code) then
            exit(Deduction."Tax deductible");
        exit(false);
    end;

    local procedure AddLine(LineText: Text; Amount: Decimal; Style: Text)
    begin
        AddRow(LineText, FormatAmount(Amount), Style);
    end;

    local procedure AddHeading(LineText: Text; Style: Text)
    begin
        AddRow(LineText, '', Style);
    end;

    local procedure AddRow(LineText: Text; AmountText: Text; Style: Text)
    begin
        if StrPos(Style, 'G') > 0 then begin
            Style := DelChr(Style, '=', 'G');
            AddRow('', '', '');
        end;
        if LineCount >= ArrayLen(LineTexts) then
            exit;
        LineCount += 1;
        LineTexts[LineCount] := CopyStr(LineText, 1, MaxStrLen(LineTexts[LineCount]));
        LineAmounts[LineCount] := CopyStr(AmountText, 1, MaxStrLen(LineAmounts[LineCount]));
        LineStyles[LineCount] := CopyStr(Style, 1, MaxStrLen(LineStyles[LineCount]));
    end;

    local procedure FormatAmount(Amount: Decimal): Text
    begin
        exit(Format(Amount, 0, '<Precision,2:2><Standard Format,0>'));
    end;

    var
        CompanyInfo: Record "Company Information";
        PerDiemSetup: Record "Per Diem Setup";
        PeriodStart: Date;
        PeriodTitle: Text;
        PrintedTxt: Text;
        EmpName: Text;
        DeptRegion: Text;
        SlipCount: Integer;
        LineCount: Integer;
        LineTexts: array[100] of Text[250];
        LineAmounts: array[100] of Text[30];
        LineStyles: array[100] of Text[10];
        NoPeriodErr: Label 'Enter a Pay Period Filter.';
        TitleTxt: Label 'Pay Slip for Month of %1', Comment = '%1 = month and year';
        CreatedLbl: Label 'CREATED:%1', Comment = '%1 = date';
        GrossPayLbl: Label 'Gross Pay';
        GrossTaxableLbl: Label '-Gross Taxable:';
        BeforeTaxLbl: Label 'Deductions Before Tax:';
        TotalBeforeTaxLbl: Label 'Total Deductions Before Tax';
        TaxablePayLbl: Label 'Taxable Pay';
        IncomeTaxLbl: Label 'Income Tax';
        ReliefsLbl: Label 'Less Personal Reliefs:';
        PAYELbl: Label 'P.A.Y.E.';
        GrossAfterTaxLbl: Label 'Gross Pay after Tax';
        AfterTaxLbl: Label 'Deductions After Tax';
        TotalAfterTaxLbl: Label 'Total Deductions After Tax';
        NetPayLbl: Label 'Net Pay';
        PerDiemLbl: Label 'Per Diem (%1 days) [Effective: %2]', Comment = '%1 = days, %2 = amount above the daily tax-free limit';
        PerDiemGivenLbl: Label 'Perdiem given';
}
