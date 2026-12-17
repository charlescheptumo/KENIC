table 89000 "KENIC Admin Cue"
{
    Caption = 'KENIC Admin Cue';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
        }
        field(10; "Failed Job Queue Entries"; Integer)
        {
            Caption = 'Failed Job Queue Entries';
            FieldClass = FlowField;
            CalcFormula = count("Job Queue Entry" where(Status = const(Error)));
            Editable = false;
        }
        field(11; "Emails in Outbox"; Integer)
        {
            Caption = 'Emails in Outbox';
            FieldClass = FlowField;
            CalcFormula = count("Email Outbox");
            Editable = false;
        }
        field(13; "Changes Today"; Integer)
        {
            Caption = 'Changes Today';
            FieldClass = FlowField;
            CalcFormula = count("Change Log Entry" where("Date and Time" = field("Today Filter")));
            Editable = false;
        }
        field(14; "Sensitive Field Changes"; Integer)
        {
            Caption = 'Sensitive Field Changes (7 days)';
            FieldClass = FlowField;
            CalcFormula = count("Change Log Entry" where("Field Log Entry Feature" = filter("Monitor Sensitive Fields" | All),
                                                         "Date and Time" = field("Week Filter")));
            Editable = false;
        }
        field(15; "Enabled Users"; Integer)
        {
            Caption = 'Enabled Users';
            FieldClass = FlowField;
            CalcFormula = count(User where(State = const(Enabled)));
            Editable = false;
        }
        field(16; "SUPER Assignments"; Integer)
        {
            Caption = 'SUPER Assignments';
            FieldClass = FlowField;
            CalcFormula = count("Access Control" where("Role ID" = const('SUPER')));
            Editable = false;
        }
        field(20; "Today Filter"; DateTime)
        {
            Caption = 'Today Filter';
            FieldClass = FlowFilter;
        }
        field(21; "Week Filter"; DateTime)
        {
            Caption = 'Week Filter';
            FieldClass = FlowFilter;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }
}
