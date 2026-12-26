namespace inspection;

using { cuid, managed, sap.common.CodeList } from '@sap/cds/common';

/** A material that can be inspected. */
entity Materials {
  key ID   : String(18);
      name : String(80) @mandatory;
      unit : String(3)  @mandatory;
}

/** O = Open, I = In process, A = Accepted, R = Rejected */
entity Statuses : CodeList {
  key code        : String(1);
      criticality : Integer; // UI colour: 0 grey, 1 red, 2 orange, 3 green
}

/** 1 = Critical, 2 = Major, 3 = Minor */
entity Severities : CodeList {
  key code        : Integer;
      criticality : Integer;
}

/** The quality inspection of one batch of a material. */
@assert.unique: { number: [number] }
entity Inspections : cuid, managed {
  number          : String(10);
  title           : String(100);
  material        : Association to Materials;
  batch           : String(10);
  plant           : String(40);
  quantity        : Decimal(13, 3);
  plannedDate     : Date;
  status          : Association to Statuses default 'O';
  decidedAt       : Timestamp;
  rejectionReason : String(500);
  findings        : Composition of many Findings on findings.inspection = $self;

  // Tell the UI which actions make sense for the current status
  canStart        : Boolean = (case when status.code = 'O' then true else false end);
  canDecide       : Boolean = (case when status.code = 'I' then true else false end);
  canEdit         : Boolean = (case when status.code in ('O', 'I') then true else false end);
}

/** A defect noticed during an inspection. */
entity Findings : cuid, managed {
  inspection       : Association to Inspections;
  description      : String(255);
  severity         : Association to Severities;
  resolved         : Boolean default false;
  correctiveAction : String(500);
}
