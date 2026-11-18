<cfscript>
    component output="false" {

        public Mail function init(required string address) {
            variables.address = arguments.address;
            return this;
        }

        public void function send(
            required string subject,
            required string body,
            required string toAddr
        ) {
            cfmail(
                to=arguments.toAddr,
                from="MedManage <#variables.address#@medmanage.me>",
                subject=arguments.subject,
                type="html",
                server="smtp.resend.com",
                port="465",
                useSSL="true",
                username="resend",
                password=application.resendApiKey
            ) {
                writeOutput(arguments.body);
            }
        }
    }
</cfscript>
