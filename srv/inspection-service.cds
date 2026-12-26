using { inspection as db } from '../db/schema';

service InspectionService @(path: '/odata/v4/inspection') {

  @odata.draft.enabled
  entity Inspections as projection on db.Inspections actions {
    /** Open -> In process */
    action start()                                    returns Inspections;
    /** In process -> Accepted. Needs all critical and major findings resolved. */
    action accept()                                   returns Inspections;
    /** In process -> Rejected. Needs a reason. */
    action reject(reason : String(500) @mandatory)    returns Inspections;
  };

  entity Findings   as projection on db.Findings;

  @readonly entity Materials  as projection on db.Materials;
  @readonly entity Statuses   as projection on db.Statuses;
  @readonly entity Severities as projection on db.Severities;
}

// Input checks
annotate InspectionService.Inspections with {
  title           @mandatory;
  material        @mandatory  @assert.target;
  batch           @mandatory;
  plannedDate     @mandatory;
  quantity        @mandatory  @assert.range: [ (0), _ ];
  // Only the service sets these
  number          @readonly;
  status          @readonly;
  decidedAt       @readonly;
  rejectionReason @readonly;
}

annotate InspectionService.Findings with {
  description @mandatory;
  severity    @mandatory  @assert.target;
}
