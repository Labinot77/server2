Config = Config or {}

Config.Title = 'Mobile Data Terminal'
Config.Subtitle = 'San Andreas'

-- Jobs that can use the MDT. `category` decides which pages and records a department sees.
Config.Departments = {
    police = { label = 'LSPD', category = 'Law Enforcement' },
    storesecurity = { label = 'Store Security', category = 'Law Enforcement' },
    doc = { label = 'DOC', category = 'Law Enforcement' },
    usmarshals = { label = 'USMS', category = 'Law Enforcement' },
    ems = { label = 'EMS', category = 'Medical' },
    judge = { label = 'DOJ', category = 'Judicial' },
    mayor = { label = 'Mayor', category = 'Judicial' },
}
Config.Categories = { 'Law Enforcement', 'Medical', 'Judicial' }

-- Job grades that get every permission (high command). Players with metadata.ishighcommand also qualify.
Config.HighCommandGrades = { ['Leidinggevende'] = true, ['Chief of Justice'] = true }

Config.WarrantDays = 7
Config.MaxJailMonths = 999

Config.Permissions = {
    { id = 'announcements.create', label = 'Create announcements', group = 'Announcements' },
    { id = 'announcements.delete', label = 'Delete announcements', group = 'Announcements' },
    { id = 'citizens.view', label = 'View citizens', group = 'Citizens' },
    { id = 'citizens.edit', label = 'Edit citizen details', group = 'Citizens' },
    { id = 'citizens.notes', label = 'Write criminal notes', group = 'Citizens' },
    { id = 'citizens.shared', label = 'Write shared notes', group = 'Citizens' },
    { id = 'staff.view', label = 'View staff', group = 'Staff' },
    { id = 'staff.edit', label = 'Edit staff', group = 'Staff' },
    { id = 'ranks.manage', label = 'Manage ranks', group = 'Settings' },
    { id = 'training.manage', label = 'Manage training ratings', group = 'Settings' },
    { id = 'bolos.manage', label = 'Manage BOLOs', group = 'BOLOs' },
    { id = 'incidents.create', label = 'Create incidents', group = 'Records' },
    { id = 'incidents.delete', label = 'Delete incidents', group = 'Records' },
    { id = 'reports.create', label = 'Create reports', group = 'Records' },
    { id = 'reports.delete', label = 'Delete reports', group = 'Records' },
    { id = 'medical.create', label = 'Create medical reports', group = 'Records' },
    { id = 'documents.create', label = 'Create documents', group = 'Records' },
    { id = 'vehicles.edit', label = 'Edit vehicle records', group = 'Records' },
    { id = 'training.reports', label = 'Write training reports', group = 'Records' },
    { id = 'evidence.manage', label = 'Manage evidence', group = 'Records' },
    { id = 'gallery.delete', label = 'Delete gallery photos', group = 'Records' },
    { id = 'boards.create', label = 'Create connection boards', group = 'Records' },
    { id = 'warrants.manage', label = 'Issue and void warrants', group = 'Justice' },
    { id = 'justice.process', label = 'Jail and fine citizens', group = 'Justice' },
    { id = 'docket.manage', label = 'Manage the court docket', group = 'DOJ' },
    { id = 'legislation.manage', label = 'Manage legislation', group = 'DOJ' },
    { id = 'penalcode.manage', label = 'Edit the penal code', group = 'DOJ' },
    { id = 'calendar.manage', label = 'Manage the calendar', group = 'Calendar' },
}

-- Permissions a member gets when no MDT rank is assigned to them, by department category.
Config.DefaultPermissions = {
    ['Law Enforcement'] = { 'citizens.view', 'citizens.notes', 'citizens.shared', 'staff.view', 'bolos.manage', 'incidents.create', 'reports.create', 'documents.create', 'evidence.manage', 'warrants.manage', 'justice.process', 'boards.create' },
    ['Medical'] = { 'citizens.view', 'citizens.shared', 'staff.view', 'medical.create', 'documents.create' },
    ['Judicial'] = { 'citizens.view', 'staff.view', 'warrants.manage', 'docket.manage', 'legislation.manage', 'documents.create' },
}

-- Old fw-mdw role permission keys, translated when a legacy role is read.
Config.LegacyPermissions = {
    ['Reports.Create'] = { 'incidents.create', 'reports.create', 'medical.create', 'documents.create', 'training.reports' },
    ['Reports.Edit'] = { 'incidents.create', 'reports.create', 'medical.create' },
    ['Reports.Delete'] = { 'incidents.delete', 'reports.delete' },
    ['Profiles.Edit'] = { 'citizens.edit', 'citizens.notes', 'citizens.shared' },
    ['Profiles.ShowNotes'] = { 'citizens.notes' },
    ['Evidence.Create'] = { 'evidence.manage' },
    ['Evidence.Edit'] = { 'evidence.manage' },
    ['Evidence.Delete'] = { 'evidence.manage' },
    ['Staff.GiveCerts'] = { 'staff.edit' },
    ['Staff.GiveStrikes'] = { 'staff.edit' },
    ['Legislation.Create'] = { 'legislation.manage' },
    ['Legislation.Edit'] = { 'legislation.manage' },
    ['Legislation.Delete'] = { 'legislation.manage' },
    ['Dashboard.ShowBulletin'] = { 'announcements.create' },
    ['Profiles.Create'] = { 'citizens.edit' },
    ['Config.EditCharges'] = { 'penalcode.manage' },
    ['Config.DeleteCharges'] = { 'penalcode.manage' },
}
