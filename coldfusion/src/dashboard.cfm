<cfinclude template="templates/auth_wall.cfm" >

<cfscript>
if (structKeyExists(session, "role")) {
    role = session.role;
}

</cfscript>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="templates/sharedHTMLHead.cfm">
    </head>

    <body>
        <cfinclude template="templates/navbar.cfm">
        <cfoutput>
            <h1>Placeholder dash for #role# until we get the calendar page</h1>
        </cfoutput>
    </body>
</html>
