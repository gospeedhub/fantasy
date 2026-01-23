// Utility function to serialize Firestore data (convert timestamps to ISO strings)
const serializeFirestoreData = (data) => {
  if (!data || typeof data !== 'object') return data;
  
  if (Array.isArray(data)) {
    return data.map(item => serializeFirestoreData(item));
  }
  
  const serialized = {};
  for (const [key, value] of Object.entries(data)) {
    if (value && typeof value === 'object') {
      // Check if it's a Firestore timestamp
      if (value._seconds !== undefined && value._nanoseconds !== undefined) {
        // Convert Firestore timestamp to ISO string
        serialized[key] = new Date(value._seconds * 1000 + value._nanoseconds / 1000000).toISOString();
      } else if (value.toDate && typeof value.toDate === 'function') {
        // Handle Firestore Timestamp objects that have toDate method
        serialized[key] = value.toDate().toISOString();
      } else if (Array.isArray(value)) {
        serialized[key] = value.map(item => serializeFirestoreData(item));
      } else {
        serialized[key] = serializeFirestoreData(value);
      }
    } else {
      serialized[key] = value;
    }
  }
  
  return serialized;
};

module.exports = {
  serializeFirestoreData
};
