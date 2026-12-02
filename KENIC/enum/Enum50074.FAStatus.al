namespace KenicCode.KenicCode;

enum 50074 "FA Status"
{
    Extensible = true;
    
    value(0; Active)
    {
        Caption = 'Active';
    }
    value(1; "Written-off")
    {
        Caption = 'Written-off';
    }
    value(2; Disposed)
    {
        Caption = 'Disposed';
    }
    value(3; Reinstated)
    {
        Caption = 'Reinstated';
    }
}
