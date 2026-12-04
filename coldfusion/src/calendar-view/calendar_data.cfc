/**
 * Reads calendar data from the database (read-only).
 * The connection itself is set up in coldfusion/.cfconfig.json; here we only use its name.
 */
component {

    variables.dsn = "medical_management_app";

    // Name of the database connection, so the checks page can use the same one
    public string function getDatasource() {
        return variables.dsn;
    }

    // Every table and column the queries below use. calendar_test.cfm checks they exist.
    public struct function requiredColumns() {
        return [
            "user": "user_id,first_name,last_name,email,date_of_birth,gender",
            "doctor": "user_id",
            "patient": "user_id",
            "appointment": "appointment_id,jitsi_room_name,start_dtz,end_dtz,meeting_title,doctor_user_id,patient_user_id,has_patient_recording_consent",
            "meeting_notes": "appointment_id,meeting_summary",
            "prescription": "prescription_id,name,instructions,dosage_amount,dosage_unit,total_medication_count,start_datetz,end_datetz,doctor_user_id",
            "medication_reminder": "id,patient_user_id,reminder_dtz,prescription_id"
        ];
    }

    // The person whose calendar it is. Returns no rows if they aren't in the doctor (or patient) table.
    public query function getPerson(required string role, required numeric userId) {
        var roleTable = roleIs(arguments.role, "doctor") ? "dbo.doctor" : "dbo.patient";
        return queryExecute("
            SELECT u.user_id, u.first_name, u.last_name
            FROM dbo.[user] u
            INNER JOIN #roleTable# r ON r.user_id = u.user_id
            WHERE u.user_id = :uid",
            {uid: {value: arguments.userId, cfsqltype: "cf_sql_bigint"}},
            {datasource: variables.dsn});
    }

    // Appointments that start in the date range, sorted by time.
    // Adds the other person's name (the patient for a doctor, the doctor for a patient)
    // and the meeting summary if one exists.
    public query function getAppointments(required string role, required numeric userId, required date rangeStart, required date rangeEnd) {
        var isDoctor = roleIs(arguments.role, "doctor");
        var myCol = isDoctor ? "a.doctor_user_id" : "a.patient_user_id";
        var otherCol = isDoctor ? "a.patient_user_id" : "a.doctor_user_id";
        return queryExecute("
            SELECT a.appointment_id,
                   a.meeting_title,
                   a.start_dtz,
                   a.end_dtz,
                   a.jitsi_room_name,
                   a.has_patient_recording_consent,
                   other.first_name AS other_first_name,
                   other.last_name  AS other_last_name,
                   mn.meeting_summary
            FROM dbo.appointment a
            INNER JOIN dbo.[user] other ON other.user_id = #otherCol#
            LEFT JOIN dbo.meeting_notes mn ON mn.appointment_id = a.appointment_id
            WHERE #myCol# = :uid
              -- Include meetings still in progress: it ends after the range starts and starts before the range ends
              AND a.end_dtz   >  :rangeStart
              AND a.start_dtz <  :rangeEnd
            ORDER BY a.start_dtz",
            rangeParams(arguments.userId, arguments.rangeStart, arguments.rangeEnd),
            {datasource: variables.dsn});
    }

    // One appointment for the details page, with the other person's info and the meeting summary.
    // Only returns a row if the appointment belongs to this user, so changing the id in the URL
    // can't show someone else's appointment.
    public query function getAppointment(required numeric appointmentId, required string role, required numeric userId) {
        var isDoctor = roleIs(arguments.role, "doctor");
        var myCol = isDoctor ? "a.doctor_user_id" : "a.patient_user_id";
        var otherCol = isDoctor ? "a.patient_user_id" : "a.doctor_user_id";
        return queryExecute("
            SELECT a.appointment_id,
                   a.meeting_title,
                   a.start_dtz,
                   a.end_dtz,
                   a.jitsi_room_name,
                   a.has_patient_recording_consent,
                   other.user_id       AS other_user_id,
                   other.first_name    AS other_first_name,
                   other.last_name     AS other_last_name,
                   other.email         AS other_email,
                   other.date_of_birth AS other_date_of_birth,
                   other.gender        AS other_gender,
                   mn.meeting_summary
            FROM dbo.appointment a
            INNER JOIN dbo.[user] other ON other.user_id = #otherCol#
            LEFT JOIN dbo.meeting_notes mn ON mn.appointment_id = a.appointment_id
            WHERE a.appointment_id = :id
              AND #myCol# = :uid",
            {
                id: {value: arguments.appointmentId, cfsqltype: "cf_sql_bigint"},
                uid: {value: arguments.userId, cfsqltype: "cf_sql_bigint"}
            },
            {datasource: variables.dsn});
    }

    // A patient's medication reminders in the date range, sorted by time,
    // with the prescription each one belongs to.
    public query function getReminders(required numeric userId, required date rangeStart, required date rangeEnd) {
        return queryExecute("
            SELECT mr.id AS reminder_id,
                   mr.reminder_dtz,
                   pr.prescription_id,
                   pr.name,
                   pr.dosage_amount,
                   pr.dosage_unit,
                   pr.instructions
            FROM dbo.medication_reminder mr
            INNER JOIN dbo.prescription pr ON pr.prescription_id = mr.prescription_id
            WHERE mr.patient_user_id = :uid
              AND mr.reminder_dtz >= :rangeStart
              AND mr.reminder_dtz <  :rangeEnd
            ORDER BY mr.reminder_dtz",
            rangeParams(arguments.userId, arguments.rangeStart, arguments.rangeEnd),
            {datasource: variables.dsn});
    }

    // One reminder for the details page, with its full prescription and the prescribing doctor.
    // Only returns a row if the reminder belongs to this patient.
    public query function getReminder(required numeric reminderId, required numeric userId) {
        return queryExecute("
            SELECT mr.id AS reminder_id,
                   mr.reminder_dtz,
                   pr.prescription_id,
                   pr.name,
                   pr.dosage_amount,
                   pr.dosage_unit,
                   pr.total_medication_count,
                   pr.start_datetz,
                   pr.end_datetz,
                   pr.instructions,
                   doc.first_name AS doctor_first_name,
                   doc.last_name  AS doctor_last_name
            FROM dbo.medication_reminder mr
            INNER JOIN dbo.prescription pr ON pr.prescription_id = mr.prescription_id
            LEFT JOIN dbo.[user] doc ON doc.user_id = pr.doctor_user_id
            WHERE mr.id = :id
              AND mr.patient_user_id = :uid",
            {
                id: {value: arguments.reminderId, cfsqltype: "cf_sql_bigint"},
                uid: {value: arguments.userId, cfsqltype: "cf_sql_bigint"}
            },
            {datasource: variables.dsn});
    }

    // This patient's other upcoming reminders for the same prescription (not the one being viewed)
    public query function getOtherReminders(required numeric prescriptionId, required numeric userId, required numeric excludeId) {
        return queryExecute("
            SELECT mr.id AS reminder_id, mr.reminder_dtz
            FROM dbo.medication_reminder mr
            WHERE mr.prescription_id = :rx
              AND mr.patient_user_id = :uid
              AND mr.id <> :excludeId
              AND mr.reminder_dtz >= :now
            ORDER BY mr.reminder_dtz",
            {
                rx: {value: arguments.prescriptionId, cfsqltype: "cf_sql_bigint"},
                uid: {value: arguments.userId, cfsqltype: "cf_sql_bigint"},
                excludeId: {value: arguments.excludeId, cfsqltype: "cf_sql_bigint"},
                now: {value: now(), cfsqltype: "cf_sql_timestamp"}
            },
            {datasource: variables.dsn});
    }

    // Only "doctor" or "patient" are allowed, since the role picks table and column names
    private boolean function roleIs(required string role, required string expected) {
        if (!listFindNoCase("doctor,patient", arguments.role)) {
            throw(message = "Role must be doctor or patient.");
        }
        return arguments.role == arguments.expected;
    }

    // Safe query values for the user id and date range
    private struct function rangeParams(required numeric userId, required date rangeStart, required date rangeEnd) {
        return {
            uid: {value: arguments.userId, cfsqltype: "cf_sql_bigint"},
            rangeStart: {value: arguments.rangeStart, cfsqltype: "cf_sql_timestamp"},
            rangeEnd: {value: arguments.rangeEnd, cfsqltype: "cf_sql_timestamp"}
        };
    }
}
