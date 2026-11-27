import 'package:rent_split/models/room.dart';

/// The mock's apartment: Mara / Dev / Jo sharing $3,200. Inputs chosen so the
/// app's real (unchanged) scoring lands exactly on the mock's figures:
/// $1,284 / $1,059 / $857.
List<Room> mockRooms() => [
      Room(
        id: 'mara',
        name: 'Front bedroom',
        tenant: 'Mara',
        sqft: 185,
        hasPrivateBath: true,
        naturalLightScore: 1,
        noiseScore: 7,
        storageScore: 4,
      ),
      Room(
        id: 'dev',
        name: 'Back bedroom',
        tenant: 'Dev',
        sqft: 150,
        hasBalcony: true,
        naturalLightScore: 8,
        noiseScore: 3,
        storageScore: 3,
      ),
      Room(
        id: 'jo',
        name: 'Small room',
        tenant: 'Jo',
        sqft: 110,
        naturalLightScore: 10,
        noiseScore: 9,
        storageScore: 5,
      ),
    ];

const mockRent = 3200.0;
const mockAddress = 'Apartment 4B, 412 Harrow St';
