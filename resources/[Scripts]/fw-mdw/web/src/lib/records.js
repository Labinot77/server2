export const createPerm = { incident: 'incidents.create', report: 'reports.create', medical: 'medical.create', document: 'documents.create', legislation: 'legislation.manage', docket: 'docket.manage', training: 'training.reports', board: 'boards.create' };
export const reportTypes = ['General', 'Use of Force', 'Arrest', 'Traffic Stop', 'Pursuit', 'Investigation', 'Supplemental', 'Field Interview'];
export const documentTypes = ['General', 'Memo', 'Policy', 'Search Warrant', 'Subpoena', 'Court Order', 'Affidavit', 'Contract'];
export const classTone = { Felony: 'red', Misdemeanor: 'amber', Infraction: 'green' };
export const vehicleFlags = [{ id: 'stolen', label: 'Stolen', tone: 'red' }, { id: 'flagged', label: 'Flagged', tone: 'amber' }, { id: 'impounded', label: 'Impounded', tone: 'purple' }, { id: 'code5', label: 'Code 5', tone: 'red' }];
