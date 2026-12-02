namespace KENICmain.KENICmain;

using Microsoft.Sales.Document;
using Microsoft.Sales.History;

pageextension 50156 "Sales Credit Memo Ext" extends "Sales Credit Memo"
{
    actions
    {
        addlast(Processing)
        {
            action(sendToRegistry)
            {
                Caption = 'Send to Registry';
                ApplicationArea = All;
                Image = PostSendTo;
                Promoted = true;
                PromotedCategory = Process;
                PromotedOnly = false;

                trigger OnAction()
                var
                    customFunction: Codeunit "Custom Function";
                    salesHeader: Record "Sales Invoice Header";
                    salesLine: Record "Sales Line";
                    cmSetup: record "Cash Management Setup";
                begin

                    //if Rec.Status <> Rec.Status::Released then begin
                    //     Error('The document must be fully approved before sending to registry');
                    // end else begin
                    cmSetup.Get();

                    Rec.TestField("Applies-to Doc. No.");

                    if rec."Domain Ledger Synced" = False then begin
                        salesHeader.Reset();
                        salesHeader.SetRange(salesHeader."No.", Rec."Applies-to Doc. No.");
                        //salesHeader.SetRange(salesHeader."Domain Ledger Synced", False);
                        if salesHeader.FindFirst then begin

                            salesLine.reset();
                            salesLine.Setrange(salesLine."Document No.", Rec."No.");
                            salesLine.Setrange(salesLine.type, salesLine.type::Item);
                            if salesLine.FindFirst() then begin

                                if (salesLine."No." <> cmSetup."Domain L2 Renewal") or
                                (salesLine."No." <> cmSetup."Domain Renewal") then begin
                                    Error('Only refunds for renewal invoices can be sent to registry');
                                end;
                            end;

                            //if DT2Date(Rec."Created Date Time") - salesHeader."Posting Date" < 30 then begin
                            if Today - salesHeader."Posting Date" < 30 then begin

                                customFunction.newSyncFromSalesCrMemo(Rec);
                                Rec."Domain Ledger Synced" := true;
                                Rec.Modify();
                            end else begin

                                Error('The original invoice number %1 was raised on date %2. You can only send credit memos raised within 30 days of the invoice date', salesHeader."No.", salesHeader."Posting Date");
                            end;
                        end;
                    end else begin
                        Error('This sales credit memo was already sent to the registry');
                    end;
                    // end;

                end;
            }
        }
    }
}