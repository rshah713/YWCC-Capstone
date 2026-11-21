<cfscript>
    component output="false" {

        public Mail function init(required string address) {
            variables.address = arguments.address;
            return this;
        }

        // spool = true (default): the email is queued and sent in the background.
        // spool = false: sent right away, so a failure throws an error the caller can catch
        //                (used by the reminder task so failed reminders can be retried).
        public void function send(
            required string subject,
            required string body,
            required string toAddr,
            boolean spool = true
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
                password=application.resendApiKey,
                spoolEnable=arguments.spool
            ) {
                writeOutput(arguments.body);
            }
        }
    }
</cfscript>
