import { app, HttpRequest, HttpResponseInit, InvocationContext } from "@azure/functions";

export async function Heartbeat(request: HttpRequest, context: InvocationContext): Promise<HttpResponseInit> {
    context.log(`Http function processed request for url "${request.url}"`);

    return { body: `ok` };
};

app.http('heartbeat', {
    methods: ['GET'],
    authLevel: 'anonymous',
    handler: Heartbeat
});
