page 89001 "System Admin Activities"
{
    Caption = 'System Health';
    PageType = CardPart;
    SourceTable = "KENIC Admin Cue";
    RefreshOnActivate = true;
    ShowFilter = false;

    layout
    {
        area(content)
        {
            cuegroup(Problems)
            {
                Caption = 'Needs attention';
                field("Failed Job Queue Entries"; Rec."Failed Job Queue Entries")
                {
                    ApplicationArea = All;
                    DrillDownPageId = "Job Queue Entries";
                    StyleExpr = JobQueueStyle;
                    ToolTip = 'Background jobs that stopped with an error.';
                }
                field("Emails in Outbox"; Rec."Emails in Outbox")
                {
                    ApplicationArea = All;
                    DrillDownPageId = "Email Outbox";
                    StyleExpr = EmailStyle;
                    ToolTip = 'Emails not sent yet (failed, queued or draft). Open the outbox to see the status and error.';
                }
            }
            cuegroup(Audit)
            {
                Caption = 'Audit trail';
                field("Changes Today"; Rec."Changes Today")
                {
                    ApplicationArea = All;
                    DrillDownPageId = "Change Log Entries";
                    ToolTip = 'Change log entries recorded today.';
                }
                field("Sensitive Field Changes"; Rec."Sensitive Field Changes")
                {
                    ApplicationArea = All;
                    DrillDownPageId = "Monitored Field Log Entries";
                    ToolTip = 'Changes to monitored sensitive fields in the last 7 days.';
                }
            }
            cuegroup(Security)
            {
                Caption = 'Users and security';
                field("Enabled Users"; Rec."Enabled Users")
                {
                    ApplicationArea = All;
                    DrillDownPageId = Users;
                    ToolTip = 'Users who can sign in.';
                }
                field("SUPER Assignments"; Rec."SUPER Assignments")
                {
                    ApplicationArea = All;
                    DrillDownPageId = "User Permission Sets";
                    ToolTip = 'SUPER permission set assignments. Keep this low.';
                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.Reset();
        if not Rec.Get() then begin
            Rec.Init();
            Rec.Insert();
        end;
        Rec.SetFilter("Today Filter", '>=%1', CreateDateTime(Today, 0T));
        Rec.SetFilter("Week Filter", '>=%1', CreateDateTime(Today - 7, 0T));
    end;

    trigger OnAfterGetRecord()
    begin
        Rec.CalcFields("Failed Job Queue Entries", "Emails in Outbox");
        JobQueueStyle := 'Favorable';
        if Rec."Failed Job Queue Entries" > 0 then
            JobQueueStyle := 'Unfavorable';
        EmailStyle := 'Favorable';
        if Rec."Emails in Outbox" > 0 then
            EmailStyle := 'Unfavorable';
    end;

    var
        JobQueueStyle: Text;
        EmailStyle: Text;
}
