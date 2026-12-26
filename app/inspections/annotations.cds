using InspectionService as service from '../../srv/inspection-service';

annotate service.Inspections with {
  ID              @UI.Hidden;
  number          @title: '{i18n>number}';
  title           @title: '{i18n>title}';
  batch           @title: '{i18n>batch}';
  plant           @title: '{i18n>plant}';
  quantity        @title: '{i18n>quantity}'  @Measures.Unit: material.unit;
  plannedDate     @title: '{i18n>plannedDate}';
  decidedAt       @title: '{i18n>decidedAt}';
  rejectionReason @title: '{i18n>rejectionReason}'  @UI.MultiLineText;
  canStart        @UI.Hidden;
  canDecide       @UI.Hidden;
  canEdit         @UI.Hidden;
  status          @title: '{i18n>status}'
                  @Common: { Text: status.name, TextArrangement: #TextOnly, ValueListWithFixedValues };
  material        @title: '{i18n>material}'
                  @Common: {
                    Text: material.name, TextArrangement: #TextFirst,
                    ValueList: {
                      CollectionPath: 'Materials',
                      Parameters: [
                        { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: material_ID, ValueListProperty: 'ID' },
                        { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' },
                        { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'unit' }
                      ]
                    }
                  };
}

annotate service.Findings with {
  ID               @UI.Hidden;
  description      @title: '{i18n>description}';
  resolved         @title: '{i18n>resolved}';
  correctiveAction @title: '{i18n>correctiveAction}';
  severity         @title: '{i18n>severity}'
                   @Common: {
                     Text: severity.name, TextArrangement: #TextOnly, ValueListWithFixedValues,
                     ValueList: {
                       CollectionPath: 'Severities',
                       Parameters: [
                         { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: severity_code, ValueListProperty: 'code' },
                         { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' }
                       ]
                     }
                   };
}

annotate service.Statuses with {
  code @title: '{i18n>status}' @Common: { Text: name, TextArrangement: #TextOnly };
}
annotate service.Severities with {
  code @title: '{i18n>severity}' @Common: { Text: name, TextArrangement: #TextOnly };
}
annotate service.Materials with {
  ID   @title: '{i18n>material}' @Common: { Text: name, TextArrangement: #TextFirst };
  name @title: '{i18n>materialName}';
  unit @title: '{i18n>unit}';
}

annotate service.Inspections with @(
  Capabilities.UpdateRestrictions.Updatable: canEdit,
  Capabilities.DeleteRestrictions.Deletable: canStart,
  UI.UpdateHidden: { $edmJson: { $Not: { $Path: 'canEdit' } } }, // no Edit button after the decision

  Capabilities.FilterRestrictions.FilterExpressionRestrictions: [
    { Property: plannedDate, AllowedExpressions: 'SingleRange' }
  ],

  UI.HeaderInfo: {
    TypeName: '{i18n>inspection}', TypeNamePlural: '{i18n>inspections}',
    Title: { Value: title }, Description: { Value: number }
  },
  UI.SelectionFields: [ status_code, material_ID, plant, plannedDate ],
  UI.PresentationVariant: {
    SortOrder: [ { Property: number, Descending: true } ],
    Visualizations: [ '@UI.LineItem' ]
  },
  UI.LineItem: [
    { Value: number, ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '7rem' } },
    { Value: title, ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '13rem' } },
    { Value: status_code, Criticality: status.criticality, ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '8rem' } },
    { Value: plannedDate, ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '8rem' } },
    { Value: material_ID, ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '16rem' } },
    { Value: batch, ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '7rem' } },
    { Value: plant, ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '8rem' } }
  ],
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'InspectionService.start',  Label: '{i18n>start}',
      ![@UI.Hidden]: { $edmJson: { $Not: { $Path: 'IsActiveEntity' } } } },
    { $Type: 'UI.DataFieldForAction', Action: 'InspectionService.accept', Label: '{i18n>accept}', Criticality: #Positive,
      ![@UI.Hidden]: { $edmJson: { $Not: { $Path: 'IsActiveEntity' } } } },
    { $Type: 'UI.DataFieldForAction', Action: 'InspectionService.reject', Label: '{i18n>reject}', Criticality: #Negative,
      ![@UI.Hidden]: { $edmJson: { $Not: { $Path: 'IsActiveEntity' } } } }
  ],
  UI.HeaderFacets: [
    { $Type: 'UI.ReferenceFacet', Target: '@UI.DataPoint#status' }
  ],
  UI.DataPoint #status: { Value: status_code, Title: '{i18n>status}', Criticality: status.criticality },
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', ID: 'Details',  Label: '{i18n>details}',  Target: '@UI.FieldGroup#details' },
    { $Type: 'UI.ReferenceFacet', ID: 'Findings', Label: '{i18n>findings}', Target: 'findings/@UI.LineItem' },
    { $Type: 'UI.ReferenceFacet', ID: 'Decision', Label: '{i18n>decision}', Target: '@UI.FieldGroup#decision' }
  ],
  UI.FieldGroup #details: { Data: [
    { Value: material_ID }, { Value: quantity }, { Value: batch },
    { Value: plant }, { Value: plannedDate }
  ] },
  UI.FieldGroup #decision: { Data: [ { Value: decidedAt }, { Value: rejectionReason } ] }
) actions {
  start  @( cds.odata.bindingparameter.name: 'in', Core.OperationAvailable: in.canStart,
            Common.SideEffects.TargetEntities: [ in ] );
  accept @( cds.odata.bindingparameter.name: 'in', Core.OperationAvailable: in.canDecide,
            Common.SideEffects.TargetEntities: [ in ] );
  reject @( cds.odata.bindingparameter.name: 'in', Core.OperationAvailable: in.canDecide,
            Common.SideEffects.TargetEntities: [ in ] )
         ( reason @title: '{i18n>rejectionReason}' @UI.MultiLineText );
};

annotate service.Findings with @(
  UI.HeaderInfo: {
    TypeName: '{i18n>finding}', TypeNamePlural: '{i18n>findings}', Title: { Value: description }
  },
  UI.LineItem: [
    { Value: description },
    { Value: severity_code, Criticality: severity.criticality },
    { Value: resolved },
    { Value: correctiveAction }
  ]
);
