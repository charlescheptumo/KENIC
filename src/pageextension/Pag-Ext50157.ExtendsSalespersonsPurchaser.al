pageextension 50157 "Extends Salespersons/Purchaser" extends "Salespersons/Purchasers"
{
    layout
    {
        modify("Commission %")
        {
            Visible = false;
        }
        Modify("Coupled to Dataverse")
        {
            Visible = false;
        }
    }
}

