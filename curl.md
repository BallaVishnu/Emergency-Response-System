# post request  
curl -X POST http://localhost:8000/requests \
-H "Content-Type: application/json" \
-d '{
  "location": "Central Camp",
  "latitude": 13.02,
  "longitude": 77.55,
  "request_type": "water",
  "description": "Drinking water required",
  "quantity": 10,
  "urgency_level": 4
}'

# create resources
curl -X POST http://localhost:8000/resources \
-H "Content-Type: application/json" \
-d '{
  "location": "Resource Camp",
  "latitude": 13.03,
  "longitude": 77.56,
  "resource_type": "water",
  "provider_name": "Volunteer Group",
  "description": "Water bottles available",
  "available_quantity": 100,
  "contact_information": "volunteer@example.com"
}'

# trigger manual matching
curl -X POST http://localhost:8000/match/REQUEST_ID
# check 
curl http://localhost:8000/match/REQUEST_ID


## endpoints
Method	Endpoint	Purpose	Code
POST	/requests	Create emergency request	createRequest()
GET	/requests/{id}	Retrieve a request	getRequest()
PUT	/requests/{id}/status	Update request status	updateRequest()
POST	/resources	Register a resource	createResource()
GET	/resources	List resources	listResources()
PUT	/resources/{id}/status	Update resource status	updateResource()
POST	/match/{id}	Trigger matching manually	match()