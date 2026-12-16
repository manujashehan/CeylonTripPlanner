const http = require('node:http');

const port = 8080;
const maxBodyBytes = 4096;

function sendJson(response, status, data) {
  response.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
  });
  response.end(JSON.stringify(data));
}

async function handleRequest(request, response) {
  if (request.method === 'GET' && request.url === '/demo/server-error') {
    sendJson(response, 500, {
      message: 'Simulated server error for the HTTP status demo.',
    });
    return;
  }

  if (request.method !== 'POST' || request.url !== '/trip-check') {
    sendJson(response, 404, { message: 'Endpoint not found.' });
    return;
  }

  const chunks = [];
  let bodyBytes = 0;

  for await (const chunk of request) {
    bodyBytes += chunk.length;

    if (bodyBytes > maxBodyBytes) {
      sendJson(response, 400, { message: 'Request body is too large.' });
      return;
    }

    chunks.push(chunk);
  }

  let trip;

  try {
    trip = JSON.parse(Buffer.concat(chunks).toString('utf8'));
  } catch {
    sendJson(response, 400, { message: 'Invalid JSON body.' });
    return;
  }

  const name = typeof trip?.name === 'string' ? trip.name.trim() : '';
  const destination =
    typeof trip?.destination === 'string' ? trip.destination.trim() : '';

  if (!name || !destination) {
    sendJson(response, 400, {
      message: 'Trip name and destination are required.',
    });
    return;
  }

  sendJson(response, 200, {
    message: 'Trip details are valid.',
    name,
    destination,
  });
}

function respond(request, response) {
  handleRequest(request, response).catch((error) => {
    console.error(error);

    if (!response.headersSent) {
      sendJson(response, 500, { message: 'Internal server error.' });
    } else {
      response.end();
    }
  });
}

const server = http.createServer(respond);

server.on('checkContinue', (request, response) => {
  response.writeContinue();
  respond(request, response);
});

server.listen(port, '127.0.0.1', () => {
  console.log(`Trip Check API listening on http://127.0.0.1:${port}`);
});