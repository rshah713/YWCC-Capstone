
<cfset dsn = "medical_management_app">

<cfparam name="url.patientUserId" default="1">
<cfif NOT isValid("integer", url.patientUserId)><cfset url.patientUserId = 1></cfif>
<cfset patientUserId = url.patientUserId>

<cfparam name="url.tab" default="active">
<cfif NOT listFindNoCase("active,past", url.tab)><cfset url.tab = "active"></cfif>
<cfset tab = lCase(url.tab)>

<cfparam name="url.prescriptionId" default="">

<!--- Patient name for the heading --->
<cfquery name="patient" datasource="#dsn#">
    SELECT u.first_name, u.last_name
    FROM patient p
    JOIN [user] u ON u.user_id = p.user_id
    WHERE p.user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
</cfquery>

<!--- READ: all of this patient's prescriptions, with the prescriber's name.
      Dates are converted in SQL so ColdFusion gets plain dates instead of datetimeoffset values. --->
<cfquery name="prescriptions" datasource="#dsn#">
    SELECT rx.prescription_id,
           rx.name,
           rx.instructions,
           rx.dosage_amount,
           rx.dosage_unit,
           rx.total_medication_count,
           CAST(rx.start_datetz AS date) AS start_date,
           CAST(rx.end_datetz AS date)   AS end_date,
           CASE WHEN rx.end_datetz >= SYSDATETIMEOFFSET() THEN 'Active' ELSE 'Past' END AS status,
           du.first_name AS doctor_first_name,
           du.last_name  AS doctor_last_name
    FROM prescription rx
    JOIN [user] du ON du.user_id = rx.doctor_user_id
    WHERE rx.patient_user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
    ORDER BY rx.start_datetz DESC
</cfquery>

<!--- Split into Active and Past with query-of-queries --->
<cfquery name="activeRx" dbtype="query">
    SELECT * FROM prescriptions WHERE status = 'Active'
</cfquery>
<cfquery name="pastRx" dbtype="query">
    SELECT * FROM prescriptions WHERE status = 'Past'
</cfquery>
<cfset shownRx = (tab EQ "past") ? pastRx : activeRx>

<!--- Selected prescription for the details section (must belong to this patient) --->
<cfset selected = {}>
<cfif isValid("integer", url.prescriptionId)>
    <cfloop query="prescriptions">
        <cfif prescriptions.prescription_id EQ url.prescriptionId>
            <cfset selected = queryGetRow(prescriptions, prescriptions.currentRow)>
            <cfbreak>
        </cfif>
    </cfloop>
<cfelseif shownRx.recordCount>
    <cfset selected = queryGetRow(shownRx, 1)>
</cfif>

<cfoutput>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <title>My Prescriptions</title>
</head>
<body>

    <header>
        <strong>[Company Title]</strong> - Medication Management System
        <nav>
            <a href="profile.cfm?patientUserId=#patientUserId#">My Profile</a> |
            <a href="prescriptions.cfm?patientUserId=#patientUserId#"><strong>My Prescriptions</strong></a> |
            <a href="reminders.cfm?patientUserId=#patientUserId#">Reminders</a> |
            <a href="##">Calendar / Telehealth</a>
        </nav>
    </header>

    <hr>

    <h1>My Prescriptions</h1>
    <p>Review your prescriptions, instructions and medication schedule.</p>

    <cfif NOT patient.recordCount>
        <p>No patient was found with ID #encodeForHTML(patientUserId)#.</p>
    <cfelse>
        <p>Patient: #encodeForHTML(patient.first_name & " " & patient.last_name)#</p>

        <p>
            <cfif tab EQ "active">
                <strong>Active (#activeRx.recordCount#)</strong>
            <cfelse>
                <a href="prescriptions.cfm?patientUserId=#patientUserId#&tab=active">Active (#activeRx.recordCount#)</a>
            </cfif>
            |
            <cfif tab EQ "past">
                <strong>Past (#pastRx.recordCount#)</strong>
            <cfelse>
                <a href="prescriptions.cfm?patientUserId=#patientUserId#&tab=past">Past (#pastRx.recordCount#)</a>
            </cfif>
        </p>

        <cfif NOT shownRx.recordCount>
            <p>You have no #tab# prescriptions.</p>
        <cfelse>
            <table border="1" cellpadding="6">
                <thead>
                    <tr>
                        <th>Medication</th>
                        <th>Dosage</th>
                        <th>Quantity</th>
                        <th>Prescriber</th>
                        <th>Dates</th>
                        <th>Actions</th>
                    </tr>
                </thead>
                <tbody>
                    <cfloop query="shownRx">
                        <tr>
                            <td>#encodeForHTML(shownRx.name)#</td>
                            <td>#encodeForHTML(shownRx.dosage_amount & " " & shownRx.dosage_unit)#</td>
                            <td>#encodeForHTML(shownRx.total_medication_count)#</td>
                            <td>Dr. #encodeForHTML(shownRx.doctor_first_name & " " & shownRx.doctor_last_name)#</td>
                            <td>#dateFormat(shownRx.start_date, "mmm d, yyyy")# - #dateFormat(shownRx.end_date, "mmm d, yyyy")#</td>
                            <td>
                                <a href="prescriptions.cfm?patientUserId=#patientUserId#&tab=#tab#&prescriptionId=#shownRx.prescription_id#">View details</a>
                                <cfif tab EQ "active">
                                    | <a href="reminders.cfm?patientUserId=#patientUserId#&prescriptionId=#shownRx.prescription_id#">Set Reminder</a>
                                </cfif>
                            </td>
                        </tr>
                    </cfloop>
                </tbody>
            </table>
        </cfif>

        <cfif NOT structIsEmpty(selected)>
            <h2>Prescription details - #encodeForHTML(selected.name)#</h2>
            <p>
                Prescription ID: #encodeForHTML(selected.prescription_id)#<br>
                Dosage: #encodeForHTML(selected.dosage_amount & " " & selected.dosage_unit)#<br>
                Quantity: #encodeForHTML(selected.total_medication_count)#<br>
                Start date: #dateFormat(selected.start_date, "mmm d, yyyy")#<br>
                End date: #dateFormat(selected.end_date, "mmm d, yyyy")#<br>
                Status: #encodeForHTML(selected.status)#<br>
                Prescriber: Dr. #encodeForHTML(selected.doctor_first_name & " " & selected.doctor_last_name)#
            </p>
            <h3>Instructions</h3>
            <p>#encodeForHTML(selected.instructions)#</p>
            <cfif selected.status EQ "Active">
                <p><a href="reminders.cfm?patientUserId=#patientUserId#&prescriptionId=#selected.prescription_id#">Set Reminder</a></p>
            </cfif>
        </cfif>
    </cfif>

</body>
</html>
</cfoutput>