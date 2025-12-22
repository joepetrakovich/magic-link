```
    ███╗   ███╗  █████╗   ██████╗  ██╗  ██████╗ ██╗     ██╗ ███╗ ██╗ ██╗ ██╗
    ████╗ ████║ ██╔══██╗ ██╔════╝  ██║ ██╔═══██ ██║     ██║ ████╗██║ ██║██╔╝
    ██╔████╔██║ ███████║ ██║  ███╗ ██║ ██║      ██║     ██║ ██╔████║ █████╔ 
    ██║╚██╔╝██║ ██╔══██║ ██║   ██║ ██║ ██║      ██║     ██║ ██║╚███║ ██╔██╗ 
    ██║ ╚═╝ ██║ ██║  ██║ ╚██████╔╝ ██║ ╚██████╗ ██████╗ ██║ ██║ ╚██║ ██║ ╚██╗
    ╚═╝     ╚═╝ ╚═╝  ╚═╝  ╚═════╝  ╚═╝  ╚═════╝ ╚═════╝ ══╝ ╚═╝  ╚═╝ ╚═╝  ╚═╝
```

A command line utility for creating the cloud infrastructure and endpoints needed to add "magic link login" auth to your application.

## What it creates

- **AWS**: Lambda functions, API Gateway, DynamoDB tables, SES email service
- **Azure**: Function App, Storage Account, Communication Services, Application Insights
- **Test App**: When completed, a test web app will open so you can test the login flow.

## Getting started

1. Install Docker
2. Build the image:

```bash
docker build --platform linux/amd64 --tag magiclink .
```

3. Run the deployment tool:

```bash
docker run -p 8080:8080 --mount target=/app -it magiclink
```

![Terminal Screenshot](./images/terminal-screenshot.png)

To restart an existing container:
```bash
docker start -i {ContainerID}
```

## Local development

After deployment, copy the generated files to your local machine for further development:

```bash
docker cp {ContainerID}:/app /local/app
```

## Next steps

After deployment, you'll get API endpoints for login and verification that you can integrate into your application. The tool will generate a test page to verify everything is working correctly.

## Security disclaimer

⚠️ **Important**: The deployed endpoints are very exposed by default for testing purposes. It is up to you to secure them properly with appropriate measures such as CORS policies, VPNs, API keys, and other security controls before using in production.
