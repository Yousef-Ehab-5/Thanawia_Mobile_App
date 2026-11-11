/// Egyptian secondary-school grades supported by the data model.
///
/// Version 1 demo data focuses on [Grade.thanaweyaAmma], but the model carries
/// all three grades so no migration is needed when the app expands.
enum Grade { secondary1, secondary2, thanaweyaAmma }

/// Thanaweya Amma academic track. Optional on listings.
enum Track { science, math, literary }
