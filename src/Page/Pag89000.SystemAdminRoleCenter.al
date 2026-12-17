page 89000 "System Admin Role Center"
{
    Caption = 'System Admin';
    PageType = RoleCenter;
    ApplicationArea = All;

    layout
    {
        area(rolecenter)
        {
            part(Activities; "System Admin Activities")
            {
                ApplicationArea = All;
            }
            part(MyJobQueue; "My Job Queue")
            {
                ApplicationArea = All;
            }
        }
    }

    actions
    {
        area(embedding)
        {
            action(EmbJobQueue)
            {
                ApplicationArea = All;
                Caption = 'Job Queue Entries';
                RunObject = page "Job Queue Entries";
            }
            action(EmbOutbox)
            {
                ApplicationArea = All;
                Caption = 'Email Outbox';
                RunObject = page "Email Outbox";
            }
            action(EmbChangeLog)
            {
                ApplicationArea = All;
                Caption = 'Change Log Entries';
                RunObject = page "Change Log Entries";
            }
            action(EmbUsers)
            {
                ApplicationArea = All;
                Caption = 'Users';
                RunObject = page Users;
            }
        }
        area(sections)
        {
            group(AuditTrail)
            {
                Caption = 'Audit Trail';
                Image = Journals;
                action(ChangeLogSetup)
                {
                    ApplicationArea = All;
                    Caption = 'Change Log Setup';
                    RunObject = page "Change Log Setup";
                }
                action(ChangeLogEntries)
                {
                    ApplicationArea = All;
                    Caption = 'Change Log Entries';
                    RunObject = page "Change Log Entries";
                }
                action(FieldMonitoringSetup)
                {
                    ApplicationArea = All;
                    Caption = 'Field Monitoring Setup';
                    RunObject = page "Field Monitoring Setup";
                }
                action(MonitoredFieldsWorksheet)
                {
                    ApplicationArea = All;
                    Caption = 'Monitored Fields Worksheet';
                    RunObject = page "Monitored Fields Worksheet";
                }
                action(MonitoredFieldLogEntries)
                {
                    ApplicationArea = All;
                    Caption = 'Monitored Field Log Entries';
                    RunObject = page "Monitored Field Log Entries";
                }
                action(RetentionPolicies)
                {
                    ApplicationArea = All;
                    Caption = 'Retention Policies';
                    RunObject = page "Retention Policy Setup List";
                }
            }
            group(UsersPermissions)
            {
                Caption = 'Users & Permissions';
                Image = HumanResources;
                action(UsersList)
                {
                    ApplicationArea = All;
                    Caption = 'Users';
                    RunObject = page Users;
                }
                action(PermissionSets)
                {
                    ApplicationArea = All;
                    Caption = 'Permission Sets';
                    RunObject = page "Permission Sets";
                }
                action(SecurityGroups)
                {
                    ApplicationArea = All;
                    Caption = 'Security Groups';
                    RunObject = page "Security Groups";
                }
                action(EffectivePermissions)
                {
                    ApplicationArea = All;
                    Caption = 'Effective Permissions';
                    RunObject = page "Effective Permissions";
                }
                action(UserSetup)
                {
                    ApplicationArea = All;
                    Caption = 'User Setup';
                    RunObject = page "User Setup";
                }
                action(ApprovalUserSetup)
                {
                    ApplicationArea = All;
                    Caption = 'Approval User Setup';
                    RunObject = page "Approval User Setup";
                }
            }
            group(Email)
            {
                Caption = 'Email';
                Image = Email;
                action(EmailAccounts)
                {
                    ApplicationArea = All;
                    Caption = 'Email Accounts';
                    RunObject = page "Email Accounts";
                }
                action(EmailViewPolicies)
                {
                    ApplicationArea = All;
                    Caption = 'Email View Policies';
                    RunObject = page "Email View Policy List";
                }
                action(EmailScenarios)
                {
                    ApplicationArea = All;
                    Caption = 'Email Scenarios';
                    RunObject = page "Email Scenario Setup";
                }
                action(EmailOutbox)
                {
                    ApplicationArea = All;
                    Caption = 'Email Outbox';
                    RunObject = page "Email Outbox";
                }
                action(SentEmails)
                {
                    ApplicationArea = All;
                    Caption = 'Sent Emails';
                    RunObject = page "Sent Emails";
                }
            }
            group(Monitoring)
            {
                Caption = 'Monitoring';
                Image = Statistics;
                action(JobQueueEntries)
                {
                    ApplicationArea = All;
                    Caption = 'Job Queue Entries';
                    RunObject = page "Job Queue Entries";
                }
                action(JobQueueLogEntries)
                {
                    ApplicationArea = All;
                    Caption = 'Job Queue Log Entries';
                    RunObject = page "Job Queue Log Entries";
                }
                action(TableInformation)
                {
                    ApplicationArea = All;
                    Caption = 'Table Information';
                    RunObject = page "Table Information";
                }
                action(FeatureManagement)
                {
                    ApplicationArea = All;
                    Caption = 'Feature Management';
                    RunObject = page "Feature Management";
                }
            }
        }
        area(processing)
        {
            action(OpenAdminCenter)
            {
                ApplicationArea = All;
                Caption = 'Admin Center';
                Image = Setup;
                ToolTip = 'Opens the Business Central admin center for backup, restore, updates and telemetry.';
                RunObject = codeunit "Open Admin Center";
            }
            action(SetUpEmail)
            {
                ApplicationArea = All;
                Caption = 'Add Email Account';
                Image = Email;
                RunObject = page "Email Account Wizard";
            }
        }
    }
}

profile SystemAdminRC
{
    Caption = 'System Admin';
    RoleCenter = "System Admin Role Center";
    ProfileDescription = 'Backup, audit trail, permissions, email, updates and monitoring in one place.';
}
