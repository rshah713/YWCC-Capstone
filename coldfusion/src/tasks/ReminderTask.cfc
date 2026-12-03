/**
 * Sends reminder emails. ColdFusion's scheduler calls execute() every minute
 * (registered in Application.cfc), with no web request.
 *   1. Medication reminders: emailed to the patient when the reminder time arrives.
 *   2. Meeting reminders: emailed to the doctor and the patient
 *      MEETING_REMINDER_MINUTES before a telehealth appointment starts.
 * Each is emailed once (tracked with medication_reminder.sent_at and
 * appointment.reminder_sent_at). Failed sends are logged to reminders.log and retried.
 */
component implements="cfide.scheduler.ITaskEventHandler" output="false" {

    // ---------- Settings ----------
    variables.MEETING_REMINDER_MINUTES = 15;          // how long before a meeting to email
    variables.EMAIL_TIME_ZONE = "America/New_York";    // times in emails are shown in Eastern Time

    // ---------- Scheduler hooks (cfide.scheduler.ITaskEventHandler) ----------
    public boolean function onTaskStart(struct context = {}) {
        return true;
    }

    public void function execute(struct context = {}) {
        sendDueReminders();
    }

    public void function onTaskEnd(struct context = {}) {}

    public void function onMisfire(struct context = {}) {}

    public void function onError(struct context = {}) {
        writeLog(file="reminders", type="error", text="Reminder task error: " & serializeJSON(arguments.context));
    }

    // ---------- Reminder logic ----------
    public string function sendDueReminders() {
        var medicationSent = sendMedicationReminders();
        var meetingEmailsSent = sendMeetingReminders();
        return "Sent #medicationSent# medication reminder email(s) and #meetingEmailsSent# meeting reminder email(s).";
    }

    private numeric function sendMedicationReminders() {
        var mail = new components.Mail("reminders");
        var sent = 0;

        // Due and not yet emailed. Only looks back 1 hour, so old reminders
        // are never mass-emailed (for example after the server was off).
        var due = queryExecute(
            "SELECT TOP (50) r.id,
                    rx.name, rx.dosage_amount, rx.dosage_unit, rx.instructions,
                    u.email, u.first_name
             FROM medication_reminder r
             JOIN prescription rx ON rx.prescription_id = r.prescription_id
             JOIN [user] u        ON u.user_id = r.patient_user_id
             WHERE r.sent_at IS NULL
               AND r.reminder_dtz <= SYSDATETIMEOFFSET()
               AND r.reminder_dtz >  DATEADD(hour, -1, SYSDATETIMEOFFSET())
             ORDER BY r.reminder_dtz",
            {},
            { datasource: application.datasourceName }
        );

        for (var i = 1; i <= due.recordCount; i++) {
            var reminderId = due.id[i];

            // Claim it first, so only one server emails it
                        if (!claimRow("medication_reminder", "id", "sent_at", reminderId)) {
                continue;
            }

            var body = "<p>Hi " & encodeForHTML(due.first_name[i]) & ",</p>"
                     & "<p>It's time to take <strong>" & encodeForHTML(due.name[i]) & "</strong> ("
                     & encodeForHTML(due.dosage_amount[i] & " " & due.dosage_unit[i]) & ").</p>";
            if (len(trim(due.instructions[i]))) {
                body &= "<p>Instructions: " & encodeForHTML(due.instructions[i]) & "</p>";
            }
            body &= "<p>This is an automated reminder from MedManage.</p>";

            try {
                mail.send(
                    subject = "Medication reminder: " & due.name[i],
                    body    = body,
                    toAddr  = due.email[i],
                    spool   = false
                );
                sent++;
            } catch (any e) {
                // Un-claim so the next run tries again
                runUpdate("UPDATE medication_reminder SET sent_at = NULL WHERE id = :id", reminderId);
                writeLog(file="reminders", type="error", text="Medication reminder #reminderId# failed: #e.message#");
            }
        }
        return sent;
    }

    private numeric function sendMeetingReminders() {
        var mail = new components.Mail("reminders");
        var sent = 0;
        var tz = variables.EMAIL_TIME_ZONE;
        // Base URL for links in emails. The 127.0.0.1 default is only for running locally
        // with CommandBox. deploy/deploy-coldfusion.sh warns when APP_BASE_URL is not set
        // in Infisical; set it in production so patients get working links.
        var appUrl = server.system.environment.APP_BASE_URL ?: "http://127.0.0.1:9091";

        // Meetings starting within the next MEETING_REMINDER_MINUTES, not yet emailed.
        // Meetings that already started are skipped.
        var meetings = queryExecute(
            "SELECT TOP (50) a.appointment_id, a.meeting_title, a.start_dtz, a.end_dtz, a.jitsi_room_name,
                    d.email AS doctor_email, d.first_name AS doctor_first_name, d.last_name AS doctor_last_name,
                    p.email AS patient_email, p.first_name AS patient_first_name, p.last_name AS patient_last_name
             FROM [appointment] a
             JOIN [user] d ON d.user_id = a.doctor_user_id
             JOIN [user] p ON p.user_id = a.patient_user_id
             WHERE a.reminder_sent_at IS NULL
               AND a.start_dtz >  SYSDATETIMEOFFSET()
               AND a.start_dtz <= DATEADD(minute, :minutesBefore, SYSDATETIMEOFFSET())
             ORDER BY a.start_dtz",
            { minutesBefore: { value: variables.MEETING_REMINDER_MINUTES, cfsqltype: "cf_sql_integer" } },
            { datasource: application.datasourceName }
        );

        for (var i = 1; i <= meetings.recordCount; i++) {
            var apptId = meetings.appointment_id[i];

                        if (!claimRow("[appointment]", "appointment_id", "reminder_sent_at", apptId)) {
                continue;
            }

            var meetingDate = dateTimeFormat(meetings.start_dtz[i], "EEE, mmm d, yyyy", tz);
            var meetingTime = dateTimeFormat(meetings.start_dtz[i], "h:nn tt", tz)
                            & " &ndash; " & dateTimeFormat(meetings.end_dtz[i], "h:nn tt", tz);
            var joinLink = appUrl & "/meeting.cfm?jitsi_room_name=" & urlEncodedFormat(meetings.jitsi_room_name[i]);
            var doctorName  = "Dr. " & meetings.doctor_first_name[i] & " " & meetings.doctor_last_name[i];
            var patientName = meetings.patient_first_name[i] & " " & meetings.patient_last_name[i];

            var recipients = [
                { email: meetings.doctor_email[i],  greeting: doctorName, withLine: "with your patient " & patientName },
                { email: meetings.patient_email[i], greeting: meetings.patient_first_name[i], withLine: "with " & doctorName }
            ];

            var okCount = 0;
            for (var r in recipients) {
                var body = "<p>Hi " & encodeForHTML(r.greeting) & ",</p>"
                         & "<p>Your telehealth meeting <strong>" & encodeForHTML(meetings.meeting_title[i]) & "</strong> "
                         & encodeForHTML(r.withLine) & " starts in about " & variables.MEETING_REMINDER_MINUTES & " minutes.</p>"
                         & "<p>Date: " & meetingDate & "<br>"
                         & "Time: " & meetingTime & " (Eastern Time)</p>"
                         & "<p><a href=""" & encodeForHTMLAttribute(joinLink) & """>Join the meeting</a> (sign in to MedManage first).</p>"
                         & "<p>This is an automated reminder from MedManage.</p>";
                try {
                    mail.send(
                        subject = "Upcoming telehealth meeting: " & meetings.meeting_title[i],
                        body    = body,
                        toAddr  = r.email,
                        spool   = false
                    );
                    okCount++;
                    sent++;
                } catch (any e) {
                    writeLog(file="reminders", type="error", text="Meeting #apptId# reminder to #r.email# failed: #e.message#");
                }
            }

            // Both failed: un-claim so the next run retries.
            // (If only one failed, it's logged; retrying would send the other person a duplicate.)
            if (okCount == 0) {
                runUpdate("UPDATE [appointment] SET reminder_sent_at = NULL WHERE appointment_id = :id", apptId);
            }
        }
        return sent;
    }

        // Marks a row as sent if it isn't already, and returns true if this call
    // claimed it (false means another server already did).
    // OUTPUT ... INTO is used because [appointment] has a trigger, and SQL Server
    // doesn't allow a plain OUTPUT clause on tables with triggers.
    // Table and column names are hardcoded by this file, never user input.
    private boolean function claimRow(
        required string tableName,
        required string idColumn,
        required string sentColumn,
        required numeric id
    ) {
        var q = queryExecute(
            "SET NOCOUNT ON;
             DECLARE @claimed TABLE (id BIGINT);
             UPDATE #arguments.tableName#
             SET #arguments.sentColumn# = SYSDATETIMEOFFSET()
             OUTPUT inserted.#arguments.idColumn# INTO @claimed
             WHERE #arguments.idColumn# = :id AND #arguments.sentColumn# IS NULL;
             SELECT COUNT(*) AS claimed FROM @claimed;",
            { id: { value: arguments.id, cfsqltype: "cf_sql_bigint" } },
            { datasource: application.datasourceName }
        );
        return q.claimed[1] == 1;
    }

    private void function runUpdate(required string sql, required numeric id) {
        queryExecute(
            arguments.sql,
            { id: { value: arguments.id, cfsqltype: "cf_sql_bigint" } },
            { datasource: application.datasourceName }
        );
    }
}