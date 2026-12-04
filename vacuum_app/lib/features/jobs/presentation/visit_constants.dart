/// Visit types (`category`) accepted by the API.
const kVisitCategories = <String>[
  'AMC Visit',
  'Service',
  'Breakdown',
  'Installation & Commissioning',
  'Inspection',
  'Workshop',
  'Trial',
  'Office',
  'Office Visit',
  'Vendor Visit',
  'Trial Pump Installation',
];

/// All `visit_status` values.
const kVisitStatuses = <String>[
  'Planned',
  'Completed',
  'Pending',
  'Rescheduled',
];

/// Values the office can set by hand. Completed / Pending are normally
/// automatic, but the backend accepts them.
const kEditableVisitStatuses = kVisitStatuses;
