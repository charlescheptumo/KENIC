namespace KENIC.KENIC;

using Microsoft.CRM.Team;

pageextension 50158 "Extends Salesperson/Purchaser " extends "Salesperson/Purchaser Card"
{
    layout
    {
        modify("Commission %")
        {
            Visible = false;
        }
        Modify("Job Title")
        {
            Visible = false;
        }
        modify("Global Dimension 1 Code")
        {
            Visible = false;
        }
        modify("Global Dimension 2 Code")
        {
            Visible = false;
        }

    }
}