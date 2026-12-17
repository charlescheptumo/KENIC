codeunit 89000 "Open Admin Center"
{
    trigger OnRun()
    var
        AzureADTenant: Codeunit "Azure AD Tenant";
    begin
        Hyperlink('https://businesscentral.dynamics.com/' + AzureADTenant.GetAadTenantId() + '/admin');
    end;
}
