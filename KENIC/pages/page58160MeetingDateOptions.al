#pragma warning disable AA0005, AA0008, AA0018, AA0021, AA0072, AA0137, AA0201, AA0206, AA0218, AA0228, AL0254, AL0424, AW0006
page 58160 "Meeting Date Options Subform"
{
    Caption = 'Proposed Dates';
    PageType = ListPart;
    SourceTable = "Meeting Date Options";
    AutoSplitKey = true;

    layout
    {
        area(Content)
        {
            repeater(Group)
            {
                field("Proposed Date"; Rec."Proposed Date")
                {
                    ApplicationArea = All;
                }
                field("Start Time"; Rec."Start Time")
                {
                    ApplicationArea = All;

                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        exit(LookupTime(Rec."Start Time", Text));
                    end;
                }
                field("End Time"; Rec."End Time")
                {
                    ApplicationArea = All;

                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        exit(LookupTime(Rec."End Time", Text));
                    end;
                }
                field("Venue"; Rec."Venue")
                {
                    ApplicationArea = All;
                }
                field("Vote Count"; Rec."Vote Count")
                {
                    ApplicationArea = All;
                }
            }
        }
    }

    // Times from 6:00 AM to 9:00 PM every 15 minutes
    local procedure LookupTime(CurrentTime: Time; var Text: Text): Boolean
    var
        TempTimeSlot: Record "Name/Value Buffer" temporary;
        Minutes: Integer;
        Hour12: Integer;
        AmPm: Text;
    begin
        Minutes := 6 * 60;
        while Minutes <= 21 * 60 do begin
            Hour12 := (Minutes div 60) mod 12;
            if Hour12 = 0 then
                Hour12 := 12;
            if Minutes < 12 * 60 then
                AmPm := 'AM'
            else
                AmPm := 'PM';
            TempTimeSlot.Init();
            TempTimeSlot.ID := Minutes;
            TempTimeSlot.Name := Format(Hour12) + ':' + Format(Minutes mod 60, 0, '<Integer,2><Filler Character,0>') + ' ' + AmPm;
            TempTimeSlot.Value := Format(Minutes div 60, 0, '<Integer,2><Filler Character,0>') + ':' + Format(Minutes mod 60, 0, '<Integer,2><Filler Character,0>');
            TempTimeSlot.Insert();
            Minutes += 15;
        end;

        TempTimeSlot.FindFirst();
        if CurrentTime <> 0T then
            if TempTimeSlot.Get((CurrentTime - 000000T) div 60000) then;

        if Page.RunModal(Page::"Name/Value Lookup", TempTimeSlot) <> Action::LookupOK then
            exit(false);
        Text := Format(000000T + TempTimeSlot.ID * 60000);
        exit(true);
    end;
}
