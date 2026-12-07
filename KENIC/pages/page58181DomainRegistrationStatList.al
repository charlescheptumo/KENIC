page 58181 "Domain Registration Stat List"
{
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "Domain Registration Statistics";
    SourceTableView = sorting(Year, "Month No.", "Registrar Name") order(descending);
    Caption = 'Domain Registration Statistics';
    Editable = false;

    layout
    {
        area(content)
        {
            repeater(Group)
            {
                field("Registrar Roid"; Rec."Registrar Roid") { ApplicationArea = All; ToolTip = 'Specifies the registrar ROID.'; }
                field("Registrar Name"; Rec."Registrar Name") { ApplicationArea = All; ToolTip = 'Specifies the registrar name.'; }
                field(Year; Rec.Year) { ApplicationArea = All; ToolTip = 'Specifies the year.'; }
                field("Month No."; Rec."Month No.") { ApplicationArea = All; ToolTip = 'Specifies the numerical month.'; }
                field("Month Name"; Rec."Month Name") { ApplicationArea = All; ToolTip = 'Specifies the name of the month.'; }
                field("Registration Count"; Rec."Registration Count") { ApplicationArea = All; ToolTip = 'Specifies the number of domains registered.'; }
                field("Last Updated"; Rec."Last Updated") { ApplicationArea = All; ToolTip = 'Specifies the last refresh timestamp.'; }
            }
        }
    }

    actions
    {
        area(processing)
        {
            action(RefreshNow)
            {
                Caption = 'Refresh Now';
                ApplicationArea = All;
                Image = Refresh;

                trigger OnAction()
                var
                    ReportMgt: Codeunit "Domain Registration Report Mgt";
                begin
                    ReportMgt.RefreshAllStatistics();
                    ApplyPeriodView();
                    CurrPage.Update(false);
                end;
            }
        }
        area(reporting)
        {
            action(DomainRegistrationsReport)
            {
                Caption = 'Domain Registrations Report';
                ApplicationArea = All;
                Image = Report;
                RunObject = report "Domain Registrations Report";
                ToolTip = 'Opens the domain registrations by registrar report.';
            }
        }
    }

    trigger OnOpenPage()
    begin
        ApplyPeriodView();
    end;

    // Shows rows up to the current month; re-run after refresh so new rows appear
    local procedure ApplyPeriodView()
    var
        Stats: Record "Domain Registration Statistics";
        CurrentYear: Integer;
        CurrentMonth: Integer;
    begin
        CurrentYear := Date2DMY(Today, 3);
        CurrentMonth := Date2DMY(Today, 2);

        Rec.MarkedOnly(false);
        Rec.ClearMarks();
        if Stats.FindSet() then
            repeat
                if (Stats.Year < CurrentYear) or ((Stats.Year = CurrentYear) and (Stats."Month No." <= CurrentMonth)) then begin
                    Rec := Stats;
                    Rec.Mark(true);
                end;
            until Stats.Next() = 0;
        Rec.MarkedOnly(true);
    end;
}